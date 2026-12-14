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

class WksalesquoteController < WkquoteController
  menu_item :wklead

  accept_api_auth :index, :edit, :update

	@@sqmutex = Mutex.new

	before_action :require_login

	before_action :check_perm_and_redirect, :only => [:index, :new, :edit, :update, :load_order_items, :download_docx]
  before_action :check_crm_admin_and_redirect, :only => [:destroy]
	include WkorderentityHelper

	def newOrderEntity(parentId, parentType)
		setupNewInvoice(parentId, parentType, params[:start_date], params[:end_date])
	end
	
	def setTempEntity(startDate, endDate, parentID, parentType, populatedItems, projectID)
		@currency = params[:inv_currency]
		super
		@invoice = WkInvoice.find(params[:invoice_id].to_i) if params[:invoice_id].present?
		if populatedItems
			@unbilled = true
			if projectID == '0'
				accountProjects = WkAccountProject.where(parent_type: parentType, parent_id: parentID.to_i)
			else
				accountProjects = WkAccountProject.where(parent_type: parentType, parent_id: parentID.to_i, project_id: projectID)
			end
			accountProjects.each do |acc_proj|
				if acc_proj.billing_type == 'TM'
					issues = getProjIssues(acc_proj.project_id.to_i)
					if @invoiceItem.present?
						issue_id = @invoiceItem.pluck(:invoice_item_id)
						issues = issues.where.not(id: issue_id) if issue_id.present?
					end
					issues.each do |issue|
						invoice_items = {}
						rate = getBillingRate(issue.project_id, issue.id)
						quantity = getIssueEstimatedHours(issue.id)
						amount = (rate || 0) * (quantity || 0)
						invoice_items = {project_id: issue.project_id, item_desc: issue.subject, rate: rate, item_quantity: quantity, item_amount: amount.round(2), billing_type: acc_proj.billing_type, issue_id: issue.id}
						loadInvItems(invoice_items)
					end
				else
					@currency = acc_proj.wk_billing_schedules&.first&.currency
					scheduledEntries = acc_proj.wk_billing_schedules.where(account_project_id: acc_proj.id)
					scheduledEntries.each do |entry|
						invoice_items = {}
						itemDesc = ""
						if isAccountBilling(entry.account_project)
							itemDesc = entry.account_project.project.name + " - " + entry.milestone
						else
							itemDesc = entry.milestone
						end
						invoice_items = {project_id: entry.account_project.project_id, item_desc: itemDesc, rate: entry.amount, item_quantity: 1, item_amount: entry.amount.round(2), billing_type: entry.account_project.billing_type, milestone_id: entry.id}
						loadInvItems(invoice_items)
					end
				end
			end
		end
	end

	def loadInvItems(invoice_items)
		@invItems[@itemCount].store 'milestone_id', invoice_items[:milestone_id] if invoice_items[:billing_type] == 'FC'
		@invItems[@itemCount].store 'project_id', invoice_items[:project_id]
		@invItems[@itemCount].store 'item_desc', invoice_items[:item_desc]
		@invItems[@itemCount].store 'item_type', 'i'
		@invItems[@itemCount].store 'rate', invoice_items[:rate]
		@invItems[@itemCount].store 'currency', @currency || Setting.plugin_redmine_wktime['wktime_currency']
		@invItems[@itemCount].store 'item_quantity', invoice_items[:item_quantity]
		@invItems[@itemCount].store 'item_amount', invoice_items[:item_amount]
		@invItems[@itemCount].store 'issue_id', invoice_items[:issue_id]  if invoice_items[:billing_type] == 'TM'
		@invItems[@itemCount].store 'billing_type', invoice_items[:billing_type]
		@itemCount = @itemCount + 1
	end

	def getInvoiceType
		'SQ'
	end

	def showProjectDD
		true
	end

	def getOrderAccountType
		'A'
	end

	def getOrderContactType
		'C'
	end
	
	def getNewHeaderLbl
		l(:label_new_sales_quote)
	end

	def getAdditionalDD
	end
	
	def addQuoteFields
		false
	end

	def getAccountLbl
		l(:field_account)
	end

	def isInvoiceController
		true
	end

	def addAdditionalTax
		false
	end
	
	def getHeaderLabel
		l(:label_sales_quote)
	end
	
	def getItemLabel
		l(:label_sales_quote_items)
	end

	def getAccountDDLbl
		l(:field_account)
	end

	def addLeadDD
		true
	end

	def deletePermission
		validateERPPermission("A_CRM_PRVLG")
	end

	def needChangedProject
		true
	end

	def addAllRows
		true
	end
	
	def getOrderNumberPrefix
		'wktime_sales_quote_no_prefix'
	end

	def check_perm_and_redirect
		unless check_permission
			render_403
			return false
		end
	end

	def check_permission
		return validateERPPermission("B_CRM_PRVLG") || validateERPPermission("A_CRM_PRVLG")
	end
	
	def check_crm_admin_and_redirect
		unless validateERPPermission("A_CRM_PRVLG")
			render_403
			return false
		end
	end

	def saveOrderInvoice(parentId, parentType,  projectId, invDate,  invoicePeriod, isgenerate, getInvoiceType)
		begin
			@@sqmutex.synchronize do
				addInvoice(parentId, parentType,  projectId, invDate,  invoicePeriod, isgenerate, getInvoiceType)
			end
		rescue => ex
		  logger.error ex.message
		end
	end

	def saveOrderRelations
	end

	def getInvoiceHeaders
		headers = [getLabelInvNum, getDateLbl, l(:field_status), getAccountLbl]
		headers
	end

	def getInvoices(invoice)
		status = invoice.status == 'o' ? l(:label_open_issues) : l(:label_closed_issues)
		invoiceArr = [invoice.invoice_number, invoice.invoice_date, status, invoice&.parent&.name]
		invoiceArr
	end

	def getSupplierAddress(invoice)
		getMainLocation + "\n" +  getAddress
	end

	def getCustomerAddress(invoice)
		invoice.parent.name + "\n" + (invoice.parent.address.blank? ? "" : invoice.parent.address.fullAddress) + (invoice&.parent_type == 'WkAccount' ? "\n" + "GST No: " + invoice&.parent&.tax_number.to_s : "")
	end

	def getOrderContract(invoice)
	end

	def storeInvoiceItemTax(totals)
		saveInvoiceItemTax(totals)
	end

	def addDescription
		true
	end
	
	def getOrderComponetsId
		'wktime_sq_components'
	end

	def includeClosedIssues
		Setting.plugin_redmine_wktime['wktime_sales_quote_closed_issues'].present? && Setting.plugin_redmine_wktime['wktime_sales_quote_closed_issues'].to_i == 1
	end

	def download_docx
		@invoice = WkInvoice.find_by!(id: params[:invoice_id], invoice_type: getInvoiceType)
		# parent is nil when deleted or outside the user's location scope
		return render_404 if @invoice.parent.nil?
		template =ProposalTemplates::DocxTemplateRegistry.new('wksalesquote').fetch(params[:template])
		proposal = sales_quote_proposal_data(@invoice)
		document = render_sales_quote_docx(template, proposal)
		filename = "#{@invoice.invoice_number.to_s.parameterize.presence || 'sales-quote'}-#{template.id}.docx"

		send_data(
			document,
			type: 'application/vnd.openxmlformats-officedocument.wordprocessingml.document',
			filename: filename,
			disposition: 'attachment'
		)
	rescue ActiveRecord::RecordNotFound, ProposalTemplates::DocxTemplateRegistry::UnknownTemplate
		render_404
	end

	private

	def sales_quote_docx_values(invoice, proposal)
		customer_name = invoice&.parent&.name.to_s
		{
			'ProposalTitle' => customer_name,
			'ProposalDate' => proposal[:quote_date],
			'QuoteNumber' => proposal[:quote_number],
			'CompanyName' => proposal[:company_name],
			'CustomerName' => customer_name,
			'CustomerRequirement' => proposal[:description],
			'SupplierAddress' => proposal[:supplier_address],
			'CustomerAddress' => proposal[:customer_address],
			'Description' => proposal[:description],
			'Currency' => proposal[:currency],
			'GrandTotal' => proposal[:grand_total],
			'AmountInWords' => proposal[:amount_in_words]
		}
	end

	def render_sales_quote_docx(template, proposal)
		ProposalTemplates::DocxTemplateRenderer.new(template.path).render(
			fields: sales_quote_docx_values(@invoice, proposal),
			items: sales_quote_docx_items(proposal),
			taxes: sales_quote_docx_items(proposal, :taxes),
			terms: sales_quote_docx_terms(proposal),
			remove_empty_collections: ['Items', 'Taxes']
		)
	end

	def sales_quote_docx_items(proposal, key = :items)
		proposal[key].each_with_index.map do |item, index|
			{
				'Index' => (index + 1).to_s,
				'Name' => item[:name],
				'BillingType' => item[:billing_type],
				'Rate' => item[:rate],
				'Quantity' => item[:quantity],
				'Currency' => item[:currency],
				'Amount' => item[:amount],
				'StartDate' => proposal[:quote_start_date],
				'EndDate' => proposal[:quote_end_date]
			}
		end
	end

	def sales_quote_docx_terms(proposal)
		proposal[:terms].each_with_index.map do |term, index|
			{'Index' => (index + 1).to_s, 'Name' => term[:name], 'Value' => term[:value]}
		end
	end

	def sales_quote_proposal_data(invoice)
		items = invoice.invoice_items.order(:project_id, :item_type, :id).to_a
		# same rows as SQL item_type != 'r' (which also skips NULL)
		project_ids = items.reject { |item| item.item_type.nil? || item.item_type == 'r' }.map(&:project_id).uniq
		components = getInvoiceComponents(
			invoice.parent_id,
			invoice.parent_type,
			project_ids,
			getOrderComponetsId
		)
		grand_total = items.sum { |item| item.original_amount || 0 }
		line_items = items.reject { |item| %w[t r].include?(item.item_type) }
		# same order as the PDF: tax rows, then round-off last
		tax_items = items.select { |item| item.item_type == 't' } + items.select { |item| item.item_type == 'r' }

		{
			company_name: Setting.app_title,
			supplier_address: getSupplierAddress(invoice),
			customer_address: getCustomerAddress(invoice),
			quote_number: invoice.invoice_number,
			quote_date: format_date(invoice.invoice_date),
			quote_start_date: format_date(invoice.start_date),
			quote_end_date: format_date(invoice.end_date),
			description: invoice.description.to_s,
			items: line_items.map { |item| sales_quote_proposal_item(item) },
			taxes: tax_items.map { |item| sales_quote_proposal_item(item) },
			currency: items.first&.original_currency.to_s,
			grand_total: proposal_decimal(grand_total),
			amount_in_words: "#{numberInWords(grand_total)} #{l(:label_only)}",
			terms: Array(components).map do |component|
				{
					name: component[:name] || component['name'],
					value: component[:value] || component['value']
				}
			end
		}
	end

	def sales_quote_proposal_item(item)
		rate = proposal_decimal(item.rate)
		percent_rate = rate.present? && item.item_type.present? && !%w[i c m a e r].include?(item.item_type)
		rate = "#{rate}%" if percent_rate

		{
			name: item.name.to_s,
			billing_type: item.item_type == 'r' ? '' : getInvoiceItemType(item).to_s,
			rate: rate,
			quantity: proposal_decimal(item.quantity),
			# templates put Currency before Rate; on a tax row that would read "$18.00%"
			currency: percent_rate ? '' : item.original_currency.to_s,
			amount: proposal_decimal(item.original_amount)
		}
	end

	def proposal_decimal(value)
		value.present? ? format('%.2f', value) : ''
	end
end
