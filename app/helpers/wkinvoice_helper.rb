# ERPmine - ERP for service industry
# Copyright (C) 2011-  Adhi software pvt ltd
#
# This program is free software; you can redistribute it and/or
# modify it under the terms of the GNU General Public License
# as published by the Free Software Foundation; either version 2
# of the License, or (at your option) any later version.
#
# This program is distributed in the hope that it will be useful,
# but WITHOUT ANY WARRANTY; without even the implied warranty of
# MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
# GNU General Public License for more details.
#
# You should have received a copy of the GNU General Public License
# along with this program; if not, write to the Free Software
# Foundation, Inc., 51 Franklin Street, Fifth Floor, Boston, MA  02110-1301, USA.

module WkinvoiceHelper
include WktimeHelper
include WkattendanceHelper
include WkaccountingHelper
include WkgltransactionHelper
include WkbillingHelper
include WkpayrollHelper


	def options_for_wktime_account(blankOption, accountType, isAccountType)
		accArr = Array.new
		if blankOption
		  accArr << [ "", ""]
		end
		hookType = call_hook(:additional_type)
		if hookType.blank? || !isAccountType
			accname = WkAccount.where(:account_type => accountType).order(:name)
		else
			accname = WkAccount.where("account_type = ? or account_type = ?", accountType, hookType).order(:name)
		end
		if !accname.blank?
			accname.each do | entry|
				accArr << [ entry.name, entry.id ]
			end
		end
		accArr
	end

	def addInvoice(parentId, parentType,  projectId, invoiceDate,invoicePeriod, isgenerate, invoiceType)
		@invoice = WkInvoice.new
		@invoice.status = 'o'
		@invoice.start_date = invoicePeriod[0]
		@invoice.end_date = invoicePeriod[1]
		@invoice.invoice_date = invoiceDate
		@invoice.modifier_id = User.current.id
		@invoice.parent_id = parentId
		@invoice.parent_type = parentType
		@invoice.invoice_type = invoiceType unless invoiceType.blank?
		@invoice.invoice_number = getPluginSetting(getOrderNumberPrefix)
		unless isgenerate
			errorMsg = saveInvoice
		else
			errorMsg = generateInvoiceItems(projectId)
		end

		unless @invoice.id.blank?
			#for mail notification
			WkInvoice.send_notification(@invoice) if @invoice.invoice_type == 'I'

			totalAmount = @invoice.invoice_items.sum(:original_amount)
			invoiceAmount = @invoice.invoice_items.where.not(:item_type => 'm').sum(:original_amount)
			# moduleAmtHash key - module name , value - [crAmount, dbAmount]
			moduleAmtHash = {'inventory' => [nil, totalAmount.round - invoiceAmount.round], getAutoPostModule => [totalAmount.round, invoiceAmount.round]}
			inverseModuleArr = ['inventory']
			transAmountArr = getTransAmountArr(moduleAmtHash, inverseModuleArr)
			if isChecked("invoice_auto_round_gl") && (totalAmount.round - totalAmount) != 0
				addRoundInvItem(totalAmount)
			end
			if totalAmount > 0 && autoPostGL(getAutoPostModule)
				transId = @invoice.gl_transaction.blank? ? nil : @invoice.gl_transaction.id
				glTransaction = postToGlTransaction('invoice', transId, @invoice.invoice_date, transAmountArr, @invoice.invoice_items[0].original_currency, invoiceDesc(@invoice,invoiceAmount), nil)
				unless glTransaction.blank?
					@invoice.gl_transaction_id = glTransaction.id
					@invoice.save
				else
					errorMsg = Hash.new
					errorMsg['trans'] = l(:error_trans_msg)
				end
			end
			Webhook.trigger(@invoice.event_name('generated'), @invoice) if isgenerate && @invoice.invoice_type == 'I'
		end
		errorMsg
	end


	def saveInvoice
		errorMsg = nil
		unless @invoice.save
			errorMsg = @invoice.errors.full_messages.join("<br>")
		else
			call_hook(:controller_after_save_invoice, {:attributes => @invoice.attributes})
		end
		errorMsg
	end

	def generateInvoices(billProject, projectId, invoiceDate,invoicePeriod)#parentId, parentType
		errorMsg = nil
		if (projectId.blank? || projectId.to_i == 0)  && !isAccountBilling(billProject)
			billProject.parent.projects.each do |project|
				errorMsg = addInvoice(billProject.parent_id, billProject.parent_type, project.id, invoiceDate, invoicePeriod, true, nil)
			end
		else
			errorMsg = addInvoice(billProject.parent_id, billProject.parent_type, projectId, invoiceDate, invoicePeriod, true, nil)
		end
		errorMsg
	end

	def generateInvoiceItems(projectId)
		if projectId.blank?  || projectId.to_i == 0
			WkAccountProject.where(parent_id: @invoice.parent_id, parent_type: @invoice.parent_type).find_each do |accProj|
				errorMsg = addInvoiceItem(accProj)
			end
		else
			accountProject = WkAccountProject.where("parent_id = ? and parent_type = ? and project_id = ?", @invoice.parent_id, @invoice.parent_type, projectId)
			errorMsg = addInvoiceItem(accountProject[0])
		end
		errorMsg
	end

	def addInvoiceItem(accountProject)
		addExpenseItems(accountProject, true) if accountProject.include_expense
		if accountProject.billing_type == 'TM'
			# Add invoice items for Time and Materiel cost
			errorMsg = saveTAMInvoiceItem(accountProject, false)
			addMaterialItem(accountProject, true) if errorMsg.blank?
		else
			# Add invoice item for fixed cost from the scheduled entries
			errorMsg = nil
			# genInvFrom = Setting.plugin_redmine_wktime['wktime_generate_invoice_from']
			genInvFrom = getUnbillEntryStart(@invoice.start_date) #genInvFrom.blank? ? @invoice.start_date : genInvFrom.to_date
			scheduledEntries = accountProject.wk_billing_schedules.where(:account_project_id => accountProject.id, :bill_date => genInvFrom .. @invoice.end_date, :invoice_id => nil)
			totalAmount = 0
			scheduledEntries.each do |entry|
				if @invoice.id.blank?
					errorMsg = saveInvoice
					unless errorMsg.blank?
						break
					end
				end
				invItem = saveFCInvoiceItem(entry)
				totalAmount = totalAmount + invItem.original_amount
				entry.invoice_id = @invoice.id
				entry.save
			end
			#Add Previous Invoice credit amount
			creditAmount = calInvPaidAmount(@invoice.parent_type,  @invoice.parent_id, accountProject.project_id, @invoice.id, true)
			# Add Taxes for the account projects
			if accountProject.apply_tax && totalAmount>0
				addTaxes(accountProject, scheduledEntries[0].currency, totalAmount)
			end
		end

		errorMsg
	end

	# Add the invoice items for the scheduled entries
	def saveFCInvoiceItem(scheduledEntry)
		invItem = @invoice.invoice_items.new()
		itemDesc = ""
		if isAccountBilling(scheduledEntry.account_project) #scheduledEntry.account_project.parent.account_billing
			itemDesc = scheduledEntry.account_project.project.name + " - " + scheduledEntry.milestone
		else
			itemDesc = scheduledEntry.milestone
		end
		invItem = updateInvoiceItem(invItem, scheduledEntry.account_project.project_id, itemDesc, scheduledEntry.amount, 1, scheduledEntry.currency, 'i',scheduledEntry.amount, nil, nil, nil )
		invItem
	end

	# Add invoice items for the particular accountProject
	# Quantity calculate from the time entries for the project
	def saveTAMInvoiceItem(accountProject, isCreate)
		# Get the rate and currency in rateHash
		rateHash = getProjectRateHash(accountProject.project_id)
		# genInvFrom = Setting.plugin_redmine_wktime['wktime_generate_invoice_from']
		genInvFrom = getUnbillEntryStart(@invoice.start_date) #genInvFrom.blank? ? @invoice.start_date : genInvFrom.to_date
		# timeEntries = TimeEntry.joins("left outer join custom_values on time_entries.id = custom_values.customized_id and custom_values.customized_type = 'TimeEntry' and custom_values.custom_field_id = #{getSettingCfId('wktime_billing_id_cf')}").where(project_id: accountProject.project_id, spent_on: genInvFrom .. @invoice.end_date).where("custom_values.value is null OR #{getSqlLengthQry("custom_values.value")} = 0 ")

		# timeEntries = TimeEntry.includes(:spent_for).where(project_id: accountProject.project_id, spent_on: genInvFrom .. @invoice.end_date, wk_spent_fors: { spent_for_type: [accountProject.parent_type, nil], spent_for_id: [accountProject.parent_id, nil], invoice_item_id: nil })
		timeEntries = WkInvoiceItem.getUnbilledTimeEntries(accountProject.project_id, genInvFrom, @invoice.end_date, accountProject.parent_id, accountProject.parent_type)
		context = { time_entries: timeEntries, invoice: @invoice, account_project: accountProject }
		Redmine::Hook.call_hook(:append_recurring_unbilled_entries, context)
		timeEntries = context[:time_entries]
		if params[:preview_billing] == 'false'
			timeEntryIDs = params[:timeEntryIDs].split(",")
			timeEntries = timeEntries.where(:id=>timeEntryIDs)
		end
		errorMsg = nil
		totalAmount = 0
		lastUserId = 0
		lastIssueId = 0
		#hashKey = 0
		itemAmount = 0
		oldIssueId = 0
		lasInvItmId = nil # Used to update TimeEntry Billing Indicator CF
		#@invItems = Hash.new{|hsh,key| hsh[key] = {} }
		# First check project has any rate if it didn't have rate then go with issue or user rate
		if rateHash.blank? || rateHash['rate'].blank? || rateHash['rate'] <= 0
			userIdVal =  Array.new
			# calculate invoice based on the user rate
			# Calculate total hours for each issue each user
			description = ""
			quantity = 0
			sumEntry = timeEntries.group(:issue_id, :user_id).sum(:hours)
			issueSumEntry = timeEntries.group(:issue_id).sum(:hours)
			issueEntryDate = timeEntries.group(:issue_id, :spent_on).count(:spent_on) # select("time_entries.issue_id, time_entries.spent_on, count(time_entries.spent_on) as spent_on_count")
			issueEntryDateHash =  Hash.new
			issueEntryDate.each do |issEntry, count|
				if issueEntryDateHash[issEntry[0]].blank?
					issueEntryDateHash[issEntry[0]] = [issEntry[1]]
				else
					issueEntryDateHash[issEntry[0]] << issEntry[1]
				end
			end
			userTotalHours = timeEntries.group(:user_id).sum(:hours)
			invDay = getInvWeekStartDay #Setting.plugin_redmine_wktime['wktime_generate_invoice_day']
			invMonthDay = getMonthStartDay #should get from settings
			invoicedUsers = Array.new # In user billing avoid repeated entry for same user in generate invoice
			invoiced_users = Array.new # In user billing avoid repeated entry for same user in unbilled invoice
			timeEntries.order(:issue_id, :user_id, :id).each_with_index do |entry, index|
				#rateHash = getUserRateHash(entry.user.custom_field_values)
				unless entry.issue.blank?
					rateHash = getIssueRateHash(entry.issue) #.custom_field_values
				else
					rateHash = nil
				end
				@currency = rateHash['currency'] unless rateHash.blank?
				isUserBilling = false
				# check issue has any rate if it didn't have rate then go with user rate
				if rateHash.blank? || rateHash['rate'].blank? || rateHash['rate'] <= 0
					rateHash = getUserRateHash(entry&.user&.wk_user)
					@currency = rateHash['currency']
					isUserBilling = true
					# Even user also don't have the rate then skip that time entry from billing
					if rateHash.blank? || rateHash['rate'].blank? || rateHash['rate'] <= 0
						next
					end
				end
				if ((lastUserId == entry.user_id && (lastIssueId == entry.issue_id || !accountProject.itemized_bill)) || (lastIssueId == entry.issue_id && !isUserBilling) || (isUserBilling && (invoicedUsers.include? entry.user_id) && !accountProject.itemized_bill)) && !isCreate
					updateBilledEntry(entry, lasInvItmId)
					next
				end
				if @invoice.id.blank? && !isCreate
					errorMsg = saveInvoice
					unless errorMsg.blank?
						break
					end
				end
				invItem = @invoice.invoice_items.new()
				description = ""
				quantity = 0
				lastIssueId = entry.issue_id
				if isUserBilling
					if accountProject.itemized_bill
						description = entry.issue.blank? ? entry.project.name : (isAccountBilling(accountProject) ? entry.project.name + ' - ' + entry.issue.subject : entry.issue.subject) + " - " + entry.user.membership(entry.project).roles[0].name
						quantity = sumEntry[[entry.issue_id, entry.user_id]]
						# amount = rateHash['rate'] * quantity
						# invItem = updateInvoiceItem(invItem, accountProject.project_id, description, rateHash['rate'], quantity, rateHash['currency'], 'i', amount, nil, nil, nil) unless isCreate
					else
						description = accountProject.project.name + " - " + entry.user.membership(entry.project).roles[0].name
						quantity = userTotalHours[entry.user_id]
						invoicedUsers << entry.user_id
						# amount = rateHash['rate'] * quantity
						# invItem = updateInvoiceItem(invItem, accountProject.project_id, description, rateHash['rate'], quantity, rateHash['currency'], 'i', amount, nil, nil, nil) unless isCreate
					end
				else
					description = entry.issue.blank? ? entry.project.name : (isAccountBilling(accountProject) ? entry.project.name + ' - ' + entry.issue.subject : entry.issue.subject)
					quantity = issueSumEntry[entry.issue_id]
					unless rateHash['rate_per'].blank?
						issuePeriod = call_hook(:get_invoice_issue_period, {:issue => entry.issue, :attributes => @invoice.attributes})
						unless issuePeriod.blank?
							servInterval = issuePeriod[0]
						else
							servInterval = [{"start" => @invoice.start_date, "end" => @invoice.end_date}]
						end
						subQuantity = 0
						servInterval.each do |period|
							periodStart = rateHash['rate_per'].upcase == 'W' ? invDay : invMonthDay
							allIntervals = getIntervals(period["start"], period["end"], rateHash['rate_per'], periodStart.to_i, true, true)
							#subQuantity = 0
							allIntervals.each do |interval|
								intervalStart = interval[0] < period["start"] ? period["start"] : interval[0]
								intervalEnd = interval[1] > period["end"] ? period["end"] : interval[1]
								teDateArr = issueEntryDateHash[entry.issue_id]
								unless teDateArr.blank? || teDateArr.empty?
									is_carryforward = entry.spent_on < @invoice.start_date
									if is_carryforward || teDateArr.any? {|teDt| teDt.between?(intervalStart, intervalEnd)}
										subQuantity = subQuantity + getDuration(intervalStart, intervalEnd, rateHash['rate_per'], quantity, false)
									end
								end
							end
						end
						#quantity = getDuration(period["start"], period["end"], rateHash['rate_per'], quantity, false)
						quantity = subQuantity
					end
					# amount = rateHash['rate'] * quantity
					# invItem = updateInvoiceItem(invItem, accountProject.project_id, description, rateHash['rate'], quantity, rateHash['currency'], 'i', amount, nil, nil, nil) unless isCreate
				end
				amount = rateHash['rate'] * quantity
				invItem = updateInvoiceItem(invItem, accountProject.project_id, description, rateHash['rate'], quantity, rateHash['currency'], 'i', amount, nil, nil, nil) unless isCreate

				if isCreate && ((oldIssueId != 0 && oldIssueId != entry.issue_id) || (timeEntries.order(:issue_id, :user_id, :id).last == entry) || (timeEntries.order(:issue_id, :user_id, :id).length == (index+1))  )
					keyVal = timeEntries.order(:issue_id, :user_id, :id).first == entry ? @itemCount : @itemCount - 1
					userIdVal << entry.id if timeEntries.order(:issue_id, :user_id, :id).last == entry || timeEntries.order(:issue_id, :user_id, :id).length == (index+1)
					@invItems[keyVal].store 'milestone_id', userIdVal
					userIdVal= []
				end
				userIdVal << entry.id
				if isCreate && ((oldIssueId == 0 || oldIssueId != entry.issue_id) || (isUserBilling && lastUserId != entry.user_id)) && !((invoiced_users.include? entry.user_id) && !accountProject.itemized_bill && isUserBilling)
					invoiced_users << entry.user_id
					itemAmount = rateHash['rate'] * quantity
					@invItems[@itemCount].store 'project_id', accountProject.project_id
					@invItems[@itemCount].store 'item_desc', description
					@invItems[@itemCount].store 'item_type', 'i'
					@invItems[@itemCount].store 'rate', rateHash['rate'].round(2)
					@invItems[@itemCount].store 'currency', rateHash['currency']
					@invItems[@itemCount].store 'item_quantity', quantity.round(4)
					@invItems[@itemCount].store 'item_amount', itemAmount.round(2)
					@invItems[@itemCount].store 'issue_id', entry.issue_id
					@invItems[@itemCount].store 'billing_type', accountProject.billing_type
					@itemCount = @itemCount + 1
					oldIssueId = entry.issue_id
					totalAmount = (totalAmount + itemAmount).round(2)
					errorMsg = totalAmount
				end
				lastUserId = entry.user_id
				unless isCreate
					lasInvItmId = invItem.id
					updateBilledEntry(entry, lasInvItmId)
					totalAmount = totalAmount + invItem.original_amount
				end
			end
		else
			pjtIdVal = Array.new
			pjtOldIdArr =  Array.new
			isContinue = false
			pjtDescription = ""
			pjtQuantity = 0
			@currency = rateHash['currency']
			sumEntry = timeEntries.group(:issue_id).sum(:hours)
			timeEntries.order(:issue_id).each_with_index do |entry, index|
				if (lastIssueId == entry.issue_id || isContinue) && !isCreate
					updateBilledEntry(entry, lasInvItmId)
					next
				end
				lastIssueId = entry.issue_id
				if @invoice.id.blank? && !isCreate
					errorMsg = saveInvoice
					unless errorMsg.blank?
						break
					end
				end
				invItem = @invoice.invoice_items.new()
				itemRateHash = rateHash
				if accountProject.itemized_bill
					rate_override = Redmine::Hook.call_hook(:get_entry_billing_rate, { entry: entry, rate_hash: rateHash, invoice: @invoice, account_project: accountProject })
					rate_override = rate_override.compact.first if rate_override.present?
					itemRateHash = rate_override if rate_override.present? && rate_override['rate'].present?
					pjtDescription =  entry.issue.blank? ? entry.project.name : (isAccountBilling(accountProject) ? entry.project.name + ' - ' + entry.issue.subject : entry.issue.subject)
					pjtQuantity = sumEntry[entry.issue_id]
					qty_override = Redmine::Hook.call_hook(:get_entry_billing_quantity, { entry: entry, rate_hash: itemRateHash, invoice: @invoice, account_project: accountProject })
					pjtQuantity = qty_override.compact.first if qty_override.present? && qty_override.compact.first.present?
					amount = itemRateHash['rate'] * pjtQuantity
					invItem = updateInvoiceItem(invItem, accountProject.project_id, pjtDescription, itemRateHash['rate'], pjtQuantity, itemRateHash['currency'], 'i', amount, nil, nil, nil, 'Issue', entry&.issue_id) unless isCreate
				else
					isContinue = true
					pjtQuantity = timeEntries.sum(:hours)
					pjtDescription = accountProject.project.name
					amount = rateHash['rate'] * pjtQuantity
					invItem = updateInvoiceItem(invItem, accountProject.project_id, pjtDescription, rateHash['rate'], pjtQuantity, rateHash['currency'], 'i', amount, nil, nil, nil) unless isCreate
				end
				if isCreate && ((oldIssueId != 0 && oldIssueId != entry.issue_id) || (timeEntries.order(:issue_id).last == entry) || (timeEntries.order(:issue_id).length == (index+1)  ))
					keyVal = timeEntries.order(:issue_id).first == entry ? @itemCount : @itemCount - 1
					pjtIdVal << entry.id if timeEntries.order(:issue_id).last == entry || timeEntries.order(:issue_id).length == (index+1)
					@invItems[keyVal].store 'milestone_id', pjtIdVal
					pjtIdVal= []
				end
				pjtIdVal << entry.id
    			if isCreate && (oldIssueId == 0 || (oldIssueId != entry.issue_id && accountProject.itemized_bill)) # need to add accountProject.itemized_billcheck to avoid duplicate entries on preview billing
					itemAmount = itemRateHash['rate'] * pjtQuantity
					@invItems[@itemCount].store 'project_id', accountProject.project_id
					@invItems[@itemCount].store 'item_desc', pjtDescription
					@invItems[@itemCount].store 'item_type', 'i'
					@invItems[@itemCount].store 'rate', itemRateHash['rate']
					@invItems[@itemCount].store 'currency', itemRateHash['currency']
					@invItems[@itemCount].store 'item_quantity', pjtQuantity.round(4)
					@invItems[@itemCount].store 'item_amount', itemAmount.round(2)
					@invItems[@itemCount].store 'issue_id', accountProject.itemized_bill ? entry.issue_id : 0
					@invItems[@itemCount].store 'invoice_item_type', accountProject.itemized_bill ? 'Issue' : ''
					@invItems[@itemCount].store 'invoice_item_id', accountProject.itemized_bill ? entry.issue_id : ''
					@invItems[@itemCount].store 'billing_type', accountProject.billing_type
					@itemCount = @itemCount + 1
					oldIssueId = entry.issue_id
					totalAmount = (totalAmount + itemAmount).round(4)
					errorMsg = totalAmount
				end
				unless isCreate
					lasInvItmId = invItem.id
					updateBilledEntry(entry, lasInvItmId)
					totalAmount = totalAmount + invItem.original_amount
				end
			end
		end
		creditAmount = calInvPaidAmount(@invoice.parent_type,  @invoice.parent_id, accountProject.project_id, @invoice.id, true) unless isCreate
		if accountProject.apply_tax && totalAmount>0 && !isCreate
			addTaxes(accountProject, rateHash['currency'], totalAmount)
		end
		errorMsg
	end

	# Update invoice item by the given invoice item Object
	def updateInvoiceItem(invItem, projectId, description, rate, quantity, org_currency, itemType, org_amount, creditInvoiceId, crPaymentItemId, productId, invoiceItemType=nil, invoiceItemID=nil)
		toCurrency = Setting.plugin_redmine_wktime['wktime_currency']
		amount = getExchangedAmount(org_currency, org_amount)
		invItem.project_id = projectId unless projectId.blank?
		invItem.name = description
		invItem.rate = rate
		invItem.original_currency = org_currency
		invItem.quantity = quantity
		invItem.item_type = itemType unless itemType.blank?
		invItem.original_amount = org_amount.round(2) #invItem.rate * invItem.quantity
		invItem.modifier_id = User.current.id
		invItem.product_id = productId
		invItem.credit_invoice_id = creditInvoiceId unless creditInvoiceId.blank?
		invItem.credit_payment_item_id = crPaymentItemId unless crPaymentItemId.blank?
		invItem.amount = amount.round(2)
		invItem.currency = toCurrency
		invItem.invoice_item_type = invoiceItemID.present? ? invoiceItemType : nil
		invItem.invoice_item_id = invoiceItemID
		invItem.save()
		invItem
	end

	# Update timeEntry/material entry Spent For with invoice_item_id
	def updateBilledEntry(billedEntry, invItemId)
		spentFor = WkSpentFor.where(:spent_id => billedEntry.id, :spent_type => billedEntry.class.name).first_or_initialize(:spent_id => billedEntry.id, :spent_type => billedEntry.class.name)
		spentFor.invoice_item_id = invItemId
		spentFor.save
	end

	# Return RateHash which contains rate and currency for project
	def getProjectRateHash(project_id)
		rateHash = Hash.new
		wk_project = WkProject.where(:project_id => project_id )
		unless wk_project.blank?
			rateHash["rate"] = wk_project.first.billing_rate.round(4) unless wk_project.first.billing_rate.blank?
			rateHash["currency"] = wk_project.first.billing_currency
		end
		rateHash
	end

	# Return RateHash which contains rate and currency for User
	def getUserRateHash(wkUserObj)
		rateHash = { "rate" => (wkUserObj&.billing_rate&.round(2) || nil), "currency" => wkUserObj&.billing_currency, "designation" => wkUserObj&.role_id }
		# userCustVals.each do |custVal|
			# case custVal.custom_field_id
				# when getSettingCfId('wktime_user_billing_rate_cf')
					# rateHash["rate"] = custVal.value.to_f
				# when getSettingCfId('wktime_user_billing_currency_cf')
					# rateHash["currency"] = custVal.value
				# when getSettingCfId('wktime_attn_designation_cf')
					# rateHash["designation"] = custVal.value
			# end
		# end
		rateHash
	end

	# Return RateHash which contains rate and currency for Issue
	# rate, rate_per and currency taken form wk_issue entity
	def getIssueRateHash(issue)  #projectCustVals
		rateHash = Hash.new
		# projectCustVals.each do |custVal|
			# case custVal.custom_field_id
				# when getSettingCfId('wktime_issue_billing_rate_cf')
					# rateHash["rate"] = custVal.value.to_f
				# when getSettingCfId('wktime_issue_billing_currency_cf')
					# rateHash["currency"] = custVal.value
			# end
		# end
		wkIssue = nil
		wkIssue = issue.wk_issue unless issue.blank?
		unless wkIssue.blank?
			rateHash["rate"] = wkIssue.rate.round(2) unless wkIssue.rate.blank?
			rateHash["rate_per"] = wkIssue.rate_per
			rateHash["currency"] = wkIssue.currency
		end
		rateHash
	end

	#Add Tax for the give accountProject
	def addTaxes(accountProject, currency, totalAmount)
		if accountProject.present?
			projectTaxes = accountProject.wk_acc_project_taxes
			projectTaxes.each do |projtax|
				invItem = @invoice.invoice_items.new()
				rate = projtax.tax.rate_pct.blank? ? 0 : projtax.tax.rate_pct
				amount = ((rate/100) * totalAmount).round(2)
				updateInvoiceItem(invItem, accountProject.project_id, projtax.tax.name, rate, nil, currency, 't', amount, nil, nil, nil)
			end
		end
	end

	#Add Tax for the product
	def add_product_taxes(product, item)
		if product.present?
			productTaxes = product&.taxes || []
			productTaxes.each do |tax|
				invItem = @invoice.invoice_items.new()
				rate = (tax.rate_pct || 0).to_f
				amount = ((rate/100) * item[:amount]).round(2)
				updateInvoiceItem(invItem, item[:project_id], tax.name, rate, nil, item[:currency], 't', amount, nil, nil, product.id)
			end
		end
	end

	# Add an invoice item for the round off value
	def addRoundInvItem(totalAmount)
		invItem = @invoice.invoice_items.new()
		updateInvoiceItem(invItem, @invoice.invoice_items[0].project_id, l(:label_round_off), nil, nil, @invoice.invoice_items[0].original_currency, 'r', (totalAmount.round - totalAmount), nil, nil, nil)
	end

	# Return the Query string with SQL length function for the given column
	def getSqlLengthQry(column)
		if ActiveRecord::Base.connection.adapter_name == 'SQLServer'
			lenSqlQry = "len(#{column})"
		else
			lenSqlQry = "length(#{column})"
		end
		lenSqlQry
	end

	# Name of the numbers in Hash
	def getNumberAsStr
		numbers_name_hash = {
		  1000000000000 => l(:label_trillion),
		  1000000000 => l(:label_billion),
		  1000000 => l(:label_million),
		  1000 => l(:label_thousand),
		  100 => l(:label_hundred),
		  90 => l(:label_ninety),
		  80 => l(:label_eighty),
		  70 => l(:label_seventy),
		  60 => l(:label_sixty),
		  50 => l(:label_fifty),
		  40 => l(:label_forty),
		  30 => l(:label_thirty),
		  20 => l(:label_twenty),
		  19=> l(:label_nineteen),
		  18=> l(:label_eighteen),
		  17=> l(:label_seventeen),
		  16=> l(:label_sixteen),
		  15=> l(:label_fifteen),
		  14=> l(:label_fourteen),
		  13=> l(:label_thirteen),
		  12=> l(:label_twelve),
		  11=> l(:label_eleven),
		  10=> l(:label_ten),
		  9 => l(:label_nine),
		  8 => l(:label_eight),
		  7 => l(:label_seven),
		  6 => l(:label_six),
		  5 => l(:label_five),
		  4 => l(:label_four),
		  3 => l(:label_three),
		  2 => l(:label_two),
		  1 => l(:label_one)
		}
	end

	# Return the given number in words
	def numberInWords (numVal)
		isNegativeNum = false
		if numVal<0
			isNegativeNum = true
			numVal = numVal*(-1)
		end
		totalNoOfDigits = (numVal.to_i.to_s).length
		quad = numVal.to_i
		numValStr = ""
		while quad > 0 do
			quadDigits = (quad.to_s).length
			currentUnit = 10 ** (totalNoOfDigits - quadDigits)
			currStr = nil
			currStr = getThreeDigitNumberStr((quad%1000))
			quad = quad/1000
			unless currStr.blank?
				currStr = currStr + " " + (currentUnit == 1 ? "" : getNumberAsStr[currentUnit])
				numValStr = numValStr.blank? || currStr.blank?  ? currStr + numValStr :  currStr + "" + numValStr
			end
		end
		numValStr = l(:label_minus) + " " + numValStr if isNegativeNum
		numValStr.lstrip.capitalize
	end

	# Return the Two digit number in words
	def getTwoDigitNumberStr(twoDigitVal)
		numStr = ""
		unless getNumberAsStr[twoDigitVal].blank?
			numStr = getNumberAsStr[twoDigitVal]
		else
			if twoDigitVal > 0
				numStr = getNumberAsStr[(twoDigitVal.to_i/10)*10] + " " + getNumberAsStr[twoDigitVal%10]
			end
		end
		numStr = " " + numStr unless numStr.blank?
		numStr
	end

	# Return the Three digit number in words
	def getThreeDigitNumberStr(thrDigitVal)
		numStr = ""
		unless getNumberAsStr[thrDigitVal].blank?
			numStr = getNumberAsStr[thrDigitVal]
		else
			if thrDigitVal > 0
				hundredStr = getNumberAsStr[thrDigitVal/100].blank? ? "" : (getNumberAsStr[thrDigitVal/100] + " " +  l(:label_hundred))
				twoDigStr = getTwoDigitNumberStr(thrDigitVal%100)
				numStr = hundredStr.blank? || twoDigStr.blank? ? (hundredStr + twoDigStr)  : (hundredStr + " "+ l('support.array.two_words_connector') + twoDigStr)
			end
		end
		numStr = " " + numStr unless numStr.blank?
		numStr
	end

	def autoPostGL(transModule)
		(!Setting.plugin_redmine_wktime["#{transModule}_auto_post_gl"].blank? && Setting.plugin_redmine_wktime["#{transModule}_auto_post_gl"].to_i == 1)
	end

	def isAccountBilling(accountProject)
		ret = false
		if accountProject.parent_type == 'WkAccount'
			ret = accountProject.parent.account_billing unless accountProject.parent.nil?
		end
		ret
	end

	def calInvPaidAmount(parentType, parentId, projectId, invoiceId, isCreate)
		totalCreditAmount = 0
		queryString = "select inv.*,i.parent_id, i.parent_type, iit.project_id, iit.original_currency, pit.id as payment_item_id, pit.original_amount, pit.payment_id, pay.paid_amount, coalesce(inv.inv_amount - pay.paid_amount, inv.inv_amount , - pay.paid_amount) as total_credit,
		 pcr.given_pay_credit, icr.given_inv_credit,
		 coalesce(inv.inv_amount - pay.paid_amount, inv.inv_amount , - pay.paid_amount, 0) -  coalesce(pcr.given_pay_credit, 0) -  coalesce(icr.given_inv_credit, 0)  as available_pay_credit, i.invoice_number from
		(select i.id, sum(it.original_amount) inv_amount
		from wk_invoices i
		left outer join wk_invoice_items it on i.id = it.invoice_id
		group by i.id) inv
		left join (select sum(original_amount) paid_amount, invoice_id from wk_payment_items where is_deleted = #{booleanFormat(false)} group by invoice_id) pay on pay.invoice_id = inv.id
		left join wk_payment_items pit on(inv.id = pit.invoice_id and pit.is_deleted = #{booleanFormat(false)})
		left join (select gcr.*, invitm.invoice_id from (select sum(original_amount) given_pay_credit, credit_payment_item_id from wk_invoice_items
		where credit_payment_item_id is not null group by credit_payment_item_id) gcr
		left join wk_payment_items invitm on (invitm.id = gcr.credit_payment_item_id and invitm.is_deleted = #{booleanFormat(false)})) pcr on (pcr.credit_payment_item_id = pit.id OR  pcr.invoice_id = inv.id)
		left join (select sum(original_amount) given_inv_credit, credit_invoice_id from wk_invoice_items
		where credit_invoice_id is not null group by credit_invoice_id) icr on (icr.credit_invoice_id = inv.id)
		left join wk_invoices i on i.id = inv.id
		left join (select i.id, min(it.id) as inv_item_id
		from wk_invoices i
		left outer join wk_invoice_items it on i.id = it.invoice_id
		group by i.id) fit on fit.id = inv.id
		left join wk_invoice_items iit on iit.id = fit.inv_item_id
		where coalesce(inv.inv_amount - pay.paid_amount, inv.inv_amount , - pay.paid_amount, 0) -  coalesce(pcr.given_pay_credit, 0) -  coalesce(icr.given_inv_credit, 0) < 0 and i.parent_type= '#{parentType}' and i.parent_id = #{parentId}   "
		if !invoiceId.blank? && invoiceId != '0'
			queryString = queryString + " and inv.id != #{invoiceId}"
		end
		if !projectId.blank? && projectId != '0'
			queryString = queryString + " and iit.project_id = #{projectId}"
		end
		queryString = queryString + " order by inv.id, pit.id desc"
		#queryString = queryString + " group by i.id "
		invEntry = WkInvoice.find_by_sql(queryString)
		lastInvId = nil
		invEntry.each do | entry |
			if lastInvId == entry.id
				next
			end
			if !entry.available_pay_credit.blank? &&  entry.available_pay_credit != 0
				@invItems[@itemCount].store 'project_id', entry.project_id
				@invItems[@itemCount].store 'item_type', 'c'
				@invItems[@itemCount].store 'rate', entry.available_pay_credit
				@invItems[@itemCount].store 'item_quantity', 1
				@invItems[@itemCount].store 'currency', entry.original_currency
				@invItems[@itemCount].store 'item_amount', entry.available_pay_credit
				totalCreditAmount = totalCreditAmount + entry.available_pay_credit
				credit_invoice_id = nil
				creditDesc = ""
				if entry.inv_amount < 0
					credit_invoice_id = entry.id
					@invItems[@itemCount].store 'milestone_id', entry.id
					@invItems[@itemCount].store 'creditfromInvoice', true
					creditDesc = l(:label_credit_from_prv_inv, :invId => entry.invoice_number)
				else
					@invItems[@itemCount].store 'milestone_id', entry.payment_item_id
					@invItems[@itemCount].store 'creditfromInvoice', false
					creditDesc =  l(:label_credit_from_prv_inv_pay, :invId => entry.invoice_number, :payId => entry.payment_id)
				end
				@invItems[@itemCount].store 'item_desc', creditDesc

				if isCreate
					invItem = WkInvoiceItem.new
					invItem.invoice_id = invoiceId
					updateInvoiceItem(invItem, entry.project_id, creditDesc, entry.available_pay_credit, 1, entry.original_currency, 'c', entry.available_pay_credit, credit_invoice_id, entry.payment_item_id, nil)
				end
				@itemCount = @itemCount + 1
			end
			lastInvId = entry.id
		end
		totalCreditAmount
	end

	def isEditableInvoice(invoiceId)
		isEditable = true
		issuedCrCount = WkInvoiceItem.where(:credit_invoice_id => invoiceId).count
		invoicePayCount = WkPaymentItem.where(:invoice_id => invoiceId).count
		isEditable = false if issuedCrCount>0 || invoicePayCount>0
		isEditable
	end

	def getUnbillEntryStart(invStartDate)
		unless @firstInterval.blank? || @firstInterval[0] == invStartDate
			genInvFrom = invStartDate
		else
			genInvFrom = Setting.plugin_redmine_wktime['wktime_generate_invoice_from']
			genInvFrom = genInvFrom.blank? ? invStartDate : genInvFrom.to_date
		end
		genInvFrom
	end

	def addMaterialItem(accountProject, isCreate)
		productArr = Array.new
		invItem = nil
		@totalMatterialAmount = 0.00
		partialMatAmount = 0.00
		genInvFrom = getUnbillEntryStart(@invoice.start_date)
		@matterialVal = Hash.new{|hsh,key| hsh[key] = {} }
		matterialEntry = WkMaterialEntry.includes(:spent_for).where(:project_id => accountProject.project_id, :spent_on => genInvFrom .. @invoice.end_date, wk_spent_fors: { spent_for_type: [accountProject.parent_type, nil], spent_for_id: [accountProject.parent_id, nil], invoice_item_id: nil })
		if params[:preview_billing] == 'false'
			materialEntryIDs = params[:materialEntryIDs].split(",")
			matterialEntry = matterialEntry.where(:id=>materialEntryIDs)
		end
		matterialEntry.each do | mEntry |
			productId = mEntry.inventory_item.product_item.product.id
			productName = mEntry.inventory_item.product_item.product.name.to_s
			productArr << productId
			brandName = mEntry.inventory_item.product_item.brand.blank? ? "" : mEntry.inventory_item.product_item.brand.name.to_s
			modelName = mEntry.inventory_item.product_item.product_model.blank? ? "" : mEntry.inventory_item.product_item.product_model.name.to_s
			assetName = ""
			unless mEntry.inventory_item.asset_property.blank?
				assetName = mEntry.inventory_item.asset_property.name
				unless mEntry.inventory_item.parent.blank? || mEntry.inventory_item.parent.asset_property.blank?
					parentName = mEntry.inventory_item.parent.asset_property.name
					assetName = parentName.to_s + " " + assetName
				end
			end
			desc = productName + " " + brandName + " " + modelName + " " + assetName
			rate = mEntry.selling_price.round(2)
			qty = mEntry.quantity.round(4)
			curr = mEntry.inventory_item.currency
			amount = (rate * qty)
			pType = mEntry.inventory_item.product_type.downcase
			productType = pType == 'i' ? 'm' : 'a'
			if @matterialVal.has_key?("#{productId}")
				oldAmount = @matterialVal["#{productId}"]["amount"].to_i
				totAmount = oldAmount + amount
				@matterialVal["#{productId}"].store "amount", "#{totAmount}"
			else
				@matterialVal["#{productId}"].store "amount", "#{amount}"
				@matterialVal["#{productId}"].store "currency", "#{curr}"
				@matterialVal["#{productId}"].store "pname", "#{productName}"
				@matterialVal["#{productId}"].store "projectId", "#{mEntry.project_id}"
				@matterialVal["#{productId}"].store "projectName", "#{mEntry.project.name}"
			end
			@invItems[@itemCount].store 'milestone_id', ''
			@invItems[@itemCount].store 'project_id', mEntry.project_id
			@invItems[@itemCount].store 'product_id', productId
			@invItems[@itemCount].store 'invoice_item_id', mEntry&.inventory_item&.id
			@invItems[@itemCount].store 'invoice_item_type', "WkInventoryItem"
			@invItems[@itemCount].store 'material_id', mEntry.id
			@invItems[@itemCount].store 'item_desc', desc
			@invItems[@itemCount].store 'item_type', productType
			@invItems[@itemCount].store 'rate', rate
			@invItems[@itemCount].store 'currency', curr
			@invItems[@itemCount].store 'item_quantity', qty.round(4)
			@invItems[@itemCount].store 'item_amount', amount

			@itemCount = @itemCount + 1
			partialMatAmount = partialMatAmount + amount.round(2)
			if isCreate
				if @invoice.id.blank? #&& !isCreate
					errorMsg = saveInvoice
					unless errorMsg.blank?
						break
					end
				end
				invItem = @invoice.invoice_items.new()
				invoice_item_id = mEntry&.inventory_item&.id || nil
				invItem = updateInvoiceItem(invItem, mEntry.project_id, desc, rate, qty, curr, productType, amount, nil, nil, productId, "WkInventoryItem", invoice_item_id)
				updateMatterial = WkMaterialEntry.find(mEntry.id)
				updateBilledEntry(updateMatterial, invItem.id)
				# updateMatterial.invoice_item_id = invItem.id
				# updateMatterial.save()
			end
		end
		@totalMatterialAmount =  partialMatAmount.round(2)
		addProductTaxes(productArr, isCreate)

		@totalMatterialAmount.round(2)
	end

	def addExpenseItems(accProject, isCreate)
		totalExpense = 0
		issueIDs = []
		genInvFrom = getUnbillEntryStart(@invoice.start_date)
		entries = WkInvoiceItem.getUnbilledTimeEntries(accProject.project_id, genInvFrom, @invoice.end_date, accProject.parent_id, accProject.parent_type, WkExpenseEntry)
		entries = entries.where(id: params[:expenseEntryIDs].split(",")) if params[:preview_billing] == "false"
		if !isCreate && entries.present?
			entries.each_with_index do |entry, index|
				items = {}
				if (issueIDs.length == 0 || !issueIDs.include?(entry.issue_id)) && (accProject.itemized_bill || index == 0) && entry.amount > 0
					description = accProject.itemized_bill ? entry.issue&.subject || accProject.project&.name : accProject.project&.name
					items.store "expense_id", [entry.id]
					items.store "project_id", accProject.project_id
					items.store "item_desc", description
					items.store "item_type", "e"
					items.store "currency", entry.currency
					items.store "item_quantity", 1
					items.store "rate", entry.amount.round(2)
					items.store "item_amount", entry.amount.round(2)
					items.store "issue_id", entry.issue_id if accProject.itemized_bill
					items.store "billing_type", accProject.billing_type
					items.store "invoice_item_id", accProject.itemized_bill ? entry.issue_id : nil
					items.store "invoice_item_type", accProject.itemized_bill ? 'Issue' : nil
					@currency = entry.currency
					@invItems.store @itemCount, items
					@itemCount = @itemCount + 1
					issueIDs << entry.issue_id
				elsif (issueIDs.include?(entry.issue_id) || !accProject.itemized_bill) && entry.amount > 0
					currentItem = @invItems.find do |key, hash|
						(hash["issue_id"] == entry.issue_id || !accProject.itemized_bill && hash["project_id"] == accProject.project_id) && hash["item_type"] == "e"
					end
					currentItem = currentItem.last
					currentItem.store "rate", currentItem["rate"] + entry.amount.round(2)
					currentItem.store "item_amount", currentItem["item_amount"] + entry.amount.round(2)
					currentItem.store "expense_id", currentItem["expense_id"] << entry.id
				end
				totalExpense += entry.amount.round(2)
			end

		# Saving Invoice and Invoice Items
		elsif isCreate
			totalExpense = entries.sum(:amount)
			@invItems.each do |key, item|
				if item["item_type"] == "e" && item["id"].blank?
					saveInvoice if @invoice&.id.blank?
					invoiceItem = @invoice.invoice_items.new()
					invoiceItem = updateInvoiceItem(invoiceItem, item["project_id"], item["item_desc"], item["rate"], 1, item["currency"], 'e', item["item_amount"], nil, nil, nil, item["invoice_item_type"], item["invoice_item_id"])
					item["id"] = invoiceItem.id
					(item["expense_id"] || []).each{|id| updateBilledEntry(WkExpenseEntry.find(id), invoiceItem.id)}
				end
			end
			# Saving Tax
			if totalExpense > 0
				(accProject.taxes || []).each do |tax|
					taxAmt = (tax.rate_pct/100) * (totalExpense || 0)
					taxinvItem = @invoice.invoice_items.new()
					updateInvoiceItem(taxinvItem, accProject.project_id, tax.name, tax.rate_pct, nil, @currency, 't', taxAmt.round(2), nil, nil, nil)
				end
			end
		end
		totalExpense
	end

	def addProductTaxes(productArr, isCreate)
		pdtArr = productArr.uniq
		pdtArr.each do | pid |
			pdtTaxesId = WkProductTax.where(:product_id => pid)
			pdtTaxesId.each do | tid |
				taxinvItem = @invoice.invoice_items.new()
				projectId = @matterialVal["#{pid}"]["projectId"]
				curr = @matterialVal["#{pid}"]["currency"]
				taxName = tid.tax.name.blank? ? " " : tid.tax.name
				rate = tid.tax.rate_pct.blank? ? 0 : tid.tax.rate_pct
				amount = (rate/100) * @matterialVal["#{pid}"]["amount"].to_i
				desc = @matterialVal["#{pid}"]["pname"] + " - " + taxName.to_s

				@totalMatterialAmount = @totalMatterialAmount + amount.round(2)
				unless isCreate
					@taxVal[@indexKey].store 'project_name', @matterialVal["#{pid}"]["projectName"]
					@taxVal[@indexKey].store 'product_id', pid
					@taxVal[@indexKey].store 'name', desc
					@taxVal[@indexKey].store 'rate', rate
					@taxVal[@indexKey].store 'project_id', projectId
					@taxVal[@indexKey].store 'currency', curr
					@taxVal[@indexKey].store 'amount', amount
					@indexKey = @indexKey + 1
				end
				updateInvoiceItem(taxinvItem, projectId, desc, rate, nil, curr, 't', amount, nil, nil, pid) if isCreate
			end
		end
	end

	def getInvoiceFrequency
		Setting.plugin_redmine_wktime['wktime_generate_invoice_period']
	end

	def getInvFreqAndFreqStart
		invFreq = getInvoiceFrequency
		invDay = getInvWeekStartDay #Setting.plugin_redmine_wktime['wktime_generate_invoice_day']
		invMonthDay = getMonthStartDay #should get from settings
		periodStart = invFreq.upcase == 'W' ? invDay : invMonthDay
		invoiceFreq = {"frequency" => invFreq, "start" => periodStart}
		invoiceFreq
	end

	# Return the invoice intervals available in the given start and end
	# invIntervalArr - Array of invoice intervals
	def getInvoiceInterval(startDate, endDate, inclusiveOfStart, inclusiveOfEnd)
		invPeriod = getInvoiceFrequency
		periodStart = getPeriodStart(invPeriod)
		invIntervalArr = getIntervals(startDate, endDate, invPeriod, periodStart, true, true)
		invIntervalArr
	end

	# Return the start of the give periodType
	def getPeriodStart(periodType)
		invDay = getInvWeekStartDay #Setting.plugin_redmine_wktime['wktime_generate_invoice_day']
		invMonthDay = getMonthStartDay #should get from settings
		periodStart = periodType&.upcase == 'W' ? invDay : invMonthDay
		periodStart
	end

	def invoiceDesc(invObj,invAmount)
		if invObj.parent_type == "WkCrmContact"
			accName = WkCrmContact.unscoped.find(invObj.parent_id)
		else
			accName = WkAccount.unscoped.find(invObj.parent_id)
		end
		inv_desc = "AccName:" + accName.name + " InvNo:#" + invObj.invoice_number.to_s + " InvoiceAmt:" + invObj.invoice_items[0].original_currency.to_s + invAmount.to_s
		inv_desc
	end

	def getInvoiceComponents(parentId, parentType, projectID, componetsId)
		invoiceComponents = []
		if componetsId == 'wktime_invoice_components'
			accProjs =  WkAccountProject.where(parent_id: parentId,parent_type: parentType, project_id: projectID)
			accProjectID =  accProjs&.first&.id
			invoiceComp = WkInvoiceComponents.getAccInvComp(accProjectID.to_i)
			if invoiceComp.present?
				invoiceComp.each do |comp|
					invoiceComponents << {name: comp.name, value: comp.value.present? ? comp.value : comp.ic_value}
				end
			end
		else
			unless Setting.plugin_redmine_wktime[componetsId].blank?
				Setting.plugin_redmine_wktime[componetsId].each do |element|
					comp = element.split('|')
					invoiceComponents << {name: comp[0], value: comp[1] || ''}
				end
			end
		end
		invoiceComponents
	end

	def saveInvoiceItemTax(totals)
		totals.each do |type, totalItem|
			totalItem.each do |id, item|
				if type == "project"
					acc_proj = WkAccountProject.getTax(id, @invoice.parent_type, @invoice.parent_id).first
					addTaxes(acc_proj, item[:currency], item[:amount])
				else
					product = WkProduct.where(id: id).first
					add_product_taxes(product, item)
				end
			end
		end
	end
end
