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

require 'csv'
class WkdashboardController < WkbaseController
	helper WkRhrChartHelper

	before_action :require_login
	accept_api_auth :get_graphs, :get_detail_report
	include WkdashboardHelper
	include WkcrmHelper
	include WktimeHelper
	include WkpayrollHelper

	def index
		if (Setting.plugin_redmine_wktime || {})['wktime_default_dashboard'] == 'hr_hub' && params[:force_admin] != '1'
			return redirect_to action: 'hr_hub'
		end
		if showDashboard && hasSettingPerm
			set_filter_session
			setMembers
			retrieve_date_range
			get_inv_payment_balance if showBilling && validateERPPermission("M_BILL")
		else
			redirect_to set_module
		end
	end

	def graph(path=params[:gPath])
		data = {}
		group_id = session[controller_name].try(:[], :group_id)
		project_id = session[controller_name].try(:[], :project_id)
		setDateRange

		begin
			allowed_paths = Dir.glob(File.expand_path('../../views/wkdashboard/*.rb', __FILE__)).map { |f| File.expand_path(f) }
			resolved = path.is_a?(String) ? allowed_paths.find { |f| File.basename(f) == File.basename(path) } : nil
			raise 'Invalid report path' unless resolved

			load(resolved)
			obj = getGraphModule(resolved)
			data = obj.chart_data({from: @from, to: @to, group_id: group_id, project_id: project_id})
			data[:url] = url_for(data[:url]) if data[:url].present?
		rescue
			data = {error: "404"}
		end

		if params[:gPath].blank?
			data[:gPath] = path
			return(data)
		else
			render(json: data)
		end
	end

	def get_detail_report
		if params[:dashboard_type] != "Emp"
			path = params[:gPath] if params[:gPath].present?
			data = nil
			group_id = session[controller_name].try(:[], :group_id)
			project_id = session[controller_name].try(:[], :project_id)
			setDateRange

			begin
				allowed_paths = Dir.glob(File.expand_path('../../views/wkdashboard/*.rb', __FILE__)).map { |f| File.expand_path(f) }
				resolved = path.is_a?(String) ? allowed_paths.find { |f| File.basename(f) == File.basename(path) } : nil
				raise 'Invalid report path' unless resolved

				load(resolved)
				obj = getGraphModule(resolved)
				data = obj.get_detail_report({from: @from, to: @to, group_id: group_id, project_id: project_id})
			rescue
				data = {error: "404"}
			end
		else
			data = getEmpDetailReport()
		end

		render(json: (data || {}))
	end

	def setDateRange
		retrieve_date_range
		@from = params[:from].to_date if params[:from].present?
		@to = params[:to].to_date if params[:to].present?

		if @from.blank? && @to.blank?
			@to = User.current.today.end_of_month
			@from = User.current.today.end_of_month - 12.months + 1.days
		elsif @from.blank? && @to.present?
			@from = @to - 12.months + 1.days
		elsif @to.blank? && @from.present?
			@to = @from + 12.months - 1.days
		end
		@to = User.current.today if @to > User.current.today
	end

	def set_filter_session
		filters = [:project_id, :group_id, :period_type, :period, :from, :to]
		super(filters)
	end

	def setMembers
		@groups = Group.where(type: "Group").sorted.all
	end

	def get_graphs
		graphDetails = params[:dashboard_type] == "Emp" ? getEmpDashboard() : (get_graphs_yaml_path.sort).map{|path| graph(path)}
		render json: {graphs: graphDetails, unseen_count: @unseen_count}
	end

	def getEmpDashboard
		data = []
		if showAttendance
			leaves = WkUserLeave.leaveCounts.map{|l| {name: l.subject, value: l.leave_count&.round(1), issue_id: l.issue_id, type: "leave"}}
			data << {title: l(:label_wk_leave), data: leaves} if leaves.present?
		end
		if showPayroll
			salary = WkSalary.getLastSalary
			net = salary.present? ? (salary.currency + " " + sprintf('%.2f', salary.net)) : nil;
			lastIncSalary = WkSalary.lastIncrementSalary || {}
			lastIncSalary.merge!({name: l(:label_last_increment), type: "incrementSalary"})
			data << {title: l(:label_salary), data: [{name: l(:label_last_salary), type: "salary", value: net, date: salary&.salary_date}, lastIncSalary]}
		end
		return data
	end

	def getEmpDetailReport()
		case params[:type]
		when "salary"
			data = {graphName: l(:label_salary)}
			data[:header] = {date: l(:label_salarydate), net: l(:label_net)}
			data[:data] = (WkSalary.lastYearSalaries || []).map{|s| {date: s.salary_date, net: s.currency+ " " +sprintf('%.2f', s.net)}}
		when "incrementSalary"
			data = {graphName: l(:label_last_increment)}
			data[:header] = {date: l(:label_salarydate), net: l(:label_net)}
			data[:data] = (WkSalary.lastIncrementSalary(true) || [])
		when "leave"
			data = {graphName: WkUserLeave.getLeaveName(params[:issue_id]) || l(:label_wk_leave)}
			data[:header] = {date: l(:label_date), available: l(:label_availability), used: l(:wk_field_used), closing: l(:wk_label_closing)}
			leaves = WkUserLeave.detailReport(params[:issue_id])
			data[:data] = leaves.map{|l| {date: l.accrual_on, available: l.balance.to_i + l.accrual, used: l.used.to_i, closing: (l.balance.to_i + l.accrual.to_i - l.used.to_i)}}
		end
		data
	end

	# ERPmine's employee dashboard. With the modern interface chosen the user
	# gets the role dashboard for the employee instead; the legacy ERPmine
	# dashboard stays one switch click away.
	def employee_dashboard
		if wk_ui_modern?
			render_role_dashboard('employee')
			return
		end
		set_filter_session
		setMembers
		retrieve_date_range
		@empDash = getEmpDashboard
	end

	def hr_hub
		@tab = params[:hub_tab].presence || 'employee'
		@user = User.current
		@is_hr_admin = validateERPPermission('A_EMP')
		@active_users_count   = @is_hr_admin ? User.active.count : nil
		@projects_count       = @is_hr_admin ? Project.active.count : nil
		@pending_leaves_count = @is_hr_admin ? WkLeaveReq.where(status: 'N').count : nil
		@my_leaves_count      = WkLeaveReq.where(user_id: @user.id).count
		@team_users           = User.active.where(parent_id: @user.id).limit(20).to_a
		@recent_invoices      = (showBilling && validateERPPermission('M_BILL')) ? WkInvoice.order(id: :desc).limit(5).to_a : []
		# Performance dashboard
		@perf_cycles_count    = WkPerformanceCycle.where(status: 'active').count
		@perf_goals_count     = WkPerformanceGoal.where(status: 'active').count
		@perf_reviews_count   = WkPerformanceReview.count
		@perf_plans_count     = WkPerformancePlan.count
		@perf_overdue_count   = WkPerformanceReview.where('due_on IS NOT NULL AND due_on < ?', Date.current).count
		# Recruitment dashboard
		@req_open_count       = WkRecruitmentRequisition.where(status: 'open').count
		@candidate_count      = WkRecruitmentCandidate.count
		@application_count    = WkRecruitmentApplication.where(status: 'active').count
		@rec_approvals_count  = WkRecruitmentApproval.where(status: 'pending').count
	end

	def get_inv_payment_balance
		from = @from
		to   = @to
		range = getToDateTime(from)..getToDateTime(to) if from && to

		invoice_scope = WkInvoice.joins(:invoice_items).where(invoice_type: "I")
		payment_scope = WkPayment.joins(payment_items: :invoice)
														.where(wk_payment_items: { is_deleted: false }, wk_invoices: { invoice_type: "I" })

		@invoice = range ? invoice_scope.where(invoice_date: range).sum("wk_invoice_items.amount") : invoice_scope.sum("wk_invoice_items.amount")
		@payment = range ? payment_scope.where(payment_date: range).sum("wk_payment_items.amount") : payment_scope.sum("wk_payment_items.amount")

		total_invoices = invoice_scope.sum("wk_invoice_items.amount")
		total_payments = payment_scope.sum("wk_payment_items.amount")

		@balance = total_invoices - total_payments
	end

	def get_inv_detail_report
		from = params[:from].presence&.to_date
		to   = params[:to].presence&.to_date
		range = getToDateTime(from)..getToDateTime(to) if from && to

		case params[:type]
		when "Invoice"
			data = { 
				graphName: l(:label_invoice),
				header: { name: l(:field_name), date: l(:label_date), amount: l(:field_amount) }
			}

			invoices = WkInvoice
				.where(invoice_date: range, invoice_type: "I")
				.order(invoice_date: :desc)

			data[:data] = invoices.map do |inv|
				amount = inv.invoice_items.sum(:amount).to_f.round(2)
				{ 
					name: inv.parent&.name, 
					date: inv.invoice_date.to_date, 
					amount: "#{inv.invoice_items.first&.currency} #{amount}" 
				}
			end

		when "Payments"
			data = { 
				graphName: l(:label_payments),
				header: { name: l(:field_name), date: l(:label_date), amount: l(:field_amount) }
			}

			payments = WkPayment
				.where(payment_date: range)
				.order(payment_date: :desc)

			data[:data] = payments.map do |pay|
				items = pay.payment_items
					.joins(:invoice)
					.where(is_deleted: false, wk_invoices: { invoice_type: "I" })

				next if items.empty?

				amount = items.sum(:amount).to_f.round(2)
				{ 
					name: pay.parent&.name, 
					date: pay.payment_date.to_date, 
					amount: "#{items.first&.currency} #{amount}" 
				}
			end.compact

		when "Balance"
			data = { 
				graphName: l(:wk_field_balance),
				header: { name: l(:field_name), balance: l(:wk_field_balance) }
			}

			invoices = WkInvoice
				.joins(:invoice_items)
				.where(invoice_type: "I")
				.group(:parent_id, :parent_type)
				.select('wk_invoices.parent_id, wk_invoices.parent_type, SUM(wk_invoice_items.amount) AS total_amount')

			payments = WkPayment
				.joins(payment_items: :invoice)
				.where(wk_payment_items: { is_deleted: false }, wk_invoices: { invoice_type: "I" })
				.group(:parent_id, :parent_type)
				.select('wk_payments.parent_id, wk_payments.parent_type, SUM(wk_payment_items.amount) AS total_amount')


			currency =  Setting.plugin_redmine_wktime['wktime_currency']

			inv_tot = invoices.each_with_object({}) do |r, h|
				next unless r.parent_id && r.parent_type
				parent_name = r.parent&.name || "N/A"
				h[[r&.parent_id, r&.parent_type, parent_name]] = r&.total_amount&.to_f
			end
			pay_tot = payments.each_with_object({}) do |r, h|
				next unless r.parent_id && r.parent_type
				parent_name = r.parent&.name || "N/A"
				h[[r&.parent_id, r&.parent_type, parent_name]] = r&.total_amount&.to_f
			end
			
			result = inv_tot.merge(pay_tot) { |_key, v1, v2| v1 - v2 }

			data[:data] = result.each_with_object([]) do |((id, type, parent_name), balance), arr|
											next if balance < 1
											arr << { name: parent_name || "N/A", balance: "#{currency} #{format('%.2f', balance)}" }
										end

		end

		render json: (data || {})
	end


	# ---- Role dashboards (executive, finance, HR admin, HR operations, team) ----
	def executive
		render_role_dashboard('executive')
	end

	def finance
		render_role_dashboard('finance')
	end

	def hr_admin
		render_role_dashboard('hr_admin')
	end

	# The Home entry: the dashboard the user's HR role opens first, else the HR
	# admin dashboard for HR administrators, else their own dashboard.
	def home
		kind = WkDashboardLayout.default_dashboard_for(User.current)
		kind = nil unless kind.present? && can_view_role_dashboard?(kind)
		kind ||= validateERPPermission('A_EMP') ? 'hr_admin' : 'employee'
		render_role_dashboard(kind)
	end

	def hr_operations
		render_role_dashboard('hr_operations')
	end

	def manager
		render_role_dashboard('manager')
	end

	def my_dashboard
		render_role_dashboard('employee')
	end

	def workforce
		render_role_dashboard('workforce')
	end

	def performance
		render_role_dashboard('performance')
	end

	def recruitment
		render_role_dashboard('recruitment')
	end

	# One card's body, fetched by the dashboard engine (data-src) and paged;
	# the same rows download as CSV or PDF from widget_export.
	def widget
		kind = params[:dashboard].to_s
		key = params[:widget].to_s
		unless WkDashboardLayout::WIDGETS.fetch(kind, []).include?(key) && can_view_role_dashboard?(kind)
			render_403
			return
		end
		load_dashboard_metrics
		body_partial = "wkdashboard/widgets/#{key}"
		# The card's own markup when it has one; a paged page of rows, or the
		# generic rows table for a card without a partial.
		if params[:page].blank? && lookup_context.exists?(body_partial, [], true)
			render :partial => body_partial
		else
			widget = WkDashboardWidgets.rows(kind, key, @metrics, :page => params[:page])
			render :partial => 'wkdashboard/widget_fragment',
			       :locals => { :dashboard => kind, :widget_key => key, :widget => widget }
		end
	end

	def widget_export
		kind = params[:dashboard].to_s
		key = params[:widget].to_s
		unless WkDashboardLayout::WIDGETS.fetch(kind, []).include?(key) && can_view_role_dashboard?(kind)
			render_403
			return
		end
		load_dashboard_metrics
		widget = WkDashboardWidgets.rows(kind, key, @metrics)
		if params[:fmt].to_s == 'pdf'
			send_data(widget_pdf(widget), :type => 'application/pdf', :filename => "#{kind}_#{key}.pdf")
		else
			lines = [['measure', 'value'].to_csv]
			widget[:rows].each { |label, value| lines << [label.to_s, value.to_s].to_csv }
			send_data(lines.join, :type => 'text/csv', :filename => "#{kind}_#{key}.csv")
		end
	end

	# "Default dashboards of access roles": which dashboard an HR role opens
	# first, and the default layout each role's dashboards start from.
	def dashboard_admin
		unless can_admin_dashboards?
			render_403
			return
		end
		@roles = WkHrRole.order(:name).to_a
		@dashboards = WkDashboardLayout::DASHBOARDS.map { |kind| [WkDashboardLayout::DASHBOARD_LABELS[kind], kind] }
	end

	# Saves the "opens first" choice of every access role on the admin page.
	def dashboard_admin_save
		unless can_admin_dashboards?
			render_403
			return
		end
		params.fetch(:defaults, {}).each do |role_id, kind|
			role = WkHrRole.find_by(:id => role_id.to_i)
			next if role.nil?
			value = kind.to_s
			role.default_dashboard = WkDashboardLayout::DASHBOARDS.include?(value) ? value : nil
			role.save(:validate => false)
		end
		flash[:notice] = l(:notice_successful_update)
		redirect_to :action => 'dashboard_admin'
	end

	# The dashboard engine posts the dragged layout here: the current user's own
	# layout, or the default layout of a role when an HR administrator edits it.
	def layout_save
		kind = params[:dashboard].to_s
		role = layout_role
		if !WkDashboardLayout::DASHBOARDS.include?(kind) || role == :forbidden || !can_view_role_dashboard?(kind)
			render_403
			return
		end
		row = WkDashboardLayout.save_layout(kind, params[:layout],
		                                    :user_id => role ? nil : User.current.id,
		                                    :role_id => role&.id)
		respond_to do |format|
			format.html { redirect_to layout_dashboard_url(kind, role) }
			format.json do
				render :json => { :message => row ? l(:label_wk_dashboard_layout_saved) : l(:error_wk_dashboard_layout_invalid) },
				       :status => row ? :ok : :unprocessable_entity
			end
		end
	end

	# Adds or removes one card on the dashboard (the edit-mode widget library).
	def layout_toggle
		kind = params[:dashboard].to_s
		key = params[:widget].to_s
		role = layout_role
		if !WkDashboardLayout::WIDGETS.fetch(kind, []).include?(key) || role == :forbidden || !can_view_role_dashboard?(kind)
			render_403
			return
		end
		user_id = role ? nil : User.current.id
		current = role ? WkDashboardLayout.role_default_layout(role.id, kind)
		               : WkDashboardLayout.stored_layout(kind, user_id, WkDashboardLayout.role_ids_for(User.current))
		toggled = WkDashboardLayout.toggle_card(kind, current, key, params[:add].to_s == '1')
		WkDashboardLayout.save_layout(kind, toggled.to_json, :user_id => user_id, :role_id => role&.id) if toggled
		redirect_to layout_dashboard_url(kind, role, '1')
	end

	def layout_reset
		kind = params[:dashboard].to_s
		role = layout_role
		if !WkDashboardLayout::DASHBOARDS.include?(kind) || role == :forbidden || !can_view_role_dashboard?(kind)
			render_403
			return
		end
		WkDashboardLayout.reset_layout(kind, :user_id => role ? nil : User.current.id, :role_id => role&.id)
		flash[:notice] = l(:notice_successful_update)
		redirect_to layout_dashboard_url(kind, role)
	end

	private

	# The dashboard an action of a kind renders; "employee" is served by
	# my_dashboard.
	def dashboard_action(kind)
		kind.to_s == 'employee' ? 'my_dashboard' : kind.to_s
	end

	# The period, department and location filters and the metric object shared
	# by the dashboard page, a single card and a card export.
	# A stored filter set is used when the request carries no explicit filter.
	def apply_saved_dashboard_filters(kind)
		return if %w[period from to department_id location_id].any? { |key| params[key].present? }
		WkDashboardFilter.stored(User.current.id, kind).each { |key, value| params[key] = value }
	end

	def load_dashboard_metrics
		@period = params[:period].to_s
		@from, @to = dashboard_period(@period, params[:from], params[:to])
		@department_id = params[:department_id].presence
		@location_id = params[:location_id].presence
		@employment_status = params[:employment_status].presence
		@currency = params[:currency].presence
		@payroll_period_id = params[:payroll_period_id].presence
		@position_id = params[:position_id].presence
		@employment_type = params[:employment_type].presence
		@legal_entity_id = params[:legal_entity_id].presence
		@metrics = WkDashboardMetrics.new(:from => @from, :to => @to, :department_id => @department_id,
		                                  :location_id => @location_id, :employment_status => @employment_status,
		                                  :currency => @currency, :payroll_period_id => @payroll_period_id,
		                                  :position_id => @position_id, :employment_type => @employment_type,
		                                  :legal_entity_id => @legal_entity_id)
		@payroll_periods = WkPayrollPeriod.order(:starts_on => :desc).limit(24).to_a if @dashboard == 'finance'
		@currencies = WkPayslip.where.not(:currency => [nil, '']).distinct.pluck(:currency).sort if %w[finance executive].include?(@dashboard)
		@positions = WkCrmEnumeration.where(:enum_type => 'PS', :active => true).order(:position, :name).to_a
		@employment_types = WkUser::EMPLOYMENT_TYPES
		@legal_entities = WkCrmEnumeration.where(:enum_type => 'LE', :active => true).order(:position, :name).to_a
	end

	def widget_pdf(widget)
		rows_pdf(widget[:title], widget[:rows])
	end

	def can_view_role_dashboard?(kind)
		kind.to_s == 'employee' || kind.to_s == 'manager' || validateERPPermission('A_EMP')
	end

	def can_admin_dashboards?
		User.current.admin? || validateERPPermission('ADM_ERP')
	end

	# The role whose default layout is being edited, nil for the user's own
	# layout, :forbidden when a role is named without the right to edit it.
	def layout_role
		return nil if params[:role_id].blank?
		can_admin_dashboards? ? WkHrRole.find_by(:id => params[:role_id].to_i) : :forbidden
	end

	def layout_dashboard_url(kind, role, edit = nil)
		url_for(:controller => 'wkdashboard', :action => dashboard_action(kind),
		        :role => role&.id, :edit => edit, :period => params[:period].presence, :from => params[:from].presence,
		        :to => params[:to].presence, :department_id => params[:department_id].presence,
		        :location_id => params[:location_id].presence)
	end

	# The five role dashboards share the period, department and location filters
	# and the metric object; each view picks the cards it shows.
	# Stores the current filter bar of a dashboard as the user's own filters.
	def filters_save
		kind = params[:dashboard].to_s
		unless can_view_role_dashboard?(kind)
			render_403
			return
		end
		unless validateERPPermission('A_EMP') || kind == 'employee' || kind == 'manager'
			render_403
			return
		end
		WkDashboardFilter.store(User.current.id, kind, params.permit(:period, :from, :to, :department_id, :location_id).to_h)
		flash[:notice] = l(:notice_successful_update)
		redirect_to :action => dashboard_action(kind)
	end

	def render_role_dashboard(kind)
		unless can_view_role_dashboard?(kind)
			render_403
			return
		end
		@role = params[:role].present? ? WkHrRole.find_by(:id => params[:role].to_i) : nil
		if params[:role].present? && !can_admin_dashboards?
			render_403
			return
		end
		@dashboard = kind
		@dashboard_action = dashboard_action(kind)
		@edit = params[:edit].to_s == '1'
		apply_saved_dashboard_filters(kind)
		load_dashboard_metrics
		if request.format.csv?
			send_data(dashboard_csv(kind, @metrics), :type => 'text/csv', :filename => "#{kind}_dashboard.csv")
			return
		end
		if request.format.pdf?
			send_data(dashboard_pdf(kind, @metrics), :type => 'application/pdf', :filename => "#{kind}_dashboard.pdf")
			return
		end
		@departments = WkCrmEnumeration.where(:enum_type => 'DEPARTMENT').order(:name).to_a
		@locations = WkCrmEnumeration.where(:enum_type => 'LOCATION').order(:name).to_a
		@team_users = User.active.where(:parent_id => User.current.id).order(:firstname, :lastname).to_a
		saved = if @role
		          WkDashboardLayout.role_default_layout(@role.id, kind)
		        else
		          WkDashboardLayout.stored_layout(kind, User.current.id, WkDashboardLayout.role_ids_for(User.current))
		        end
		@dashboard_layout = WkDashboardLayout.positions(kind, saved)
		@layout_visible_keys = WkDashboardLayout.visible_keys(kind, saved)
		render :action => 'role_dashboard'
	end

	# The period quick-select of the scraped dashboard filter bar. An explicit
	# from/to wins; otherwise the named period is resolved against today.
	def dashboard_period(period, from_value, to_value)
		today = Date.current
		explicit_from = parse_dashboard_date(from_value)
		explicit_to = parse_dashboard_date(to_value)
		if period == 'custom' || (explicit_from.present? && period.blank?)
			return [explicit_from || today - 1.year + 1.day, explicit_to || today]
		end
		case period
		when 'today'    then [today, today]
		when 'week'     then [today.beginning_of_week, today.end_of_week]
		when 'month'    then [today.beginning_of_month, today.end_of_month]
		when 'quarter'  then [today.beginning_of_quarter, today.end_of_quarter]
		when 'year'     then [today.beginning_of_year, today.end_of_year]
		when 'last30'   then [today - 29, today]
		else                 [today - 1.year + 1.day, today]
		end
	end

	# The dashboard numbers as CSV: one row per measure, so the export matches
	# what the cards show for the same period and filters.
	# The same measures as the CSV, laid out as a PDF table.
	def dashboard_pdf(kind, metrics)
		rows = dashboard_measures(kind, metrics)
		rows_pdf("#{kind.tr('_', ' ').capitalize} dashboard", rows)
	end

	# A measure table on a portrait A4 page (the dashboard and card exports).
	def rows_pdf(title, rows)
		pdf = Redmine::Export::PDF::ITCPDF.new(current_language, 'P')
		pdf.add_page
		pdf.SetFontStyle('B', 14)
		pdf.RDMCell(0, 8, title.to_s, 0, 1)
		pdf.SetFontStyle('', 9)
		pdf.Ln(2)
		pdf.SetFillColor(238, 241, 246)
		pdf.RDMCell(120, 6, 'Measure', 1, 0, 'L', 1)
		pdf.RDMCell(60, 6, 'Value', 1, 1, 'L', 1)
		rows.each do |name, value|
			pdf.RDMCell(120, 6, name.to_s, 1, 0, 'L')
			pdf.RDMCell(60, 6, value.to_s, 1, 1, 'L')
		end
		pdf.output
	end

	def dashboard_measures(kind, metrics)
		case kind
		when 'executive'
			[['Total workforce', metrics.headcount], ['Hires in period', metrics.hires],
			 ['Employee turnover %', metrics.turnover_percent], ['Retention rate %', metrics.retention_percent],
			 ['Exits in period', metrics.exits], ['Payroll cost', metrics.payroll_cost],
			 ['Open positions', metrics.open_requisitions], ['Candidates in pipeline', metrics.applications_in_pipeline],
			 ['Hires (recruitment)', metrics.hires_in_period]]
		when 'finance'
			[['Total payroll cost', metrics.payroll_cost], ['Gross salary', metrics.gross_salary],
			 ['Net salary', metrics.net_salary], ['Employee deductions', metrics.employee_deductions],
			 ['Employer contributions', metrics.employer_contributions],
			 ['Reimbursements to pay', metrics.reimbursements_to_pay],
			 ['Approved claims to pay', metrics.approved_claims_to_pay]]
		when 'hr_admin', 'hr_operations'
			[['Leave requests waiting', metrics.pending_leave_requests], ['Attendance corrections waiting', metrics.pending_corrections],
			 ['Timesheet requests waiting', metrics.pending_timesheets], ['Requisition approvals waiting', metrics.pending_requisition_approvals],
			 ['Overdue reviews', metrics.overdue_reviews], ['Open checklist tasks', metrics.open_checklist_tasks],
			 ['Overdue checklist tasks', metrics.overdue_checklist_tasks], ['Documents expiring in 30 days', metrics.expiring_documents],
			 ['Announcements awaiting acknowledgement', metrics.announcements_awaiting_acknowledgement]]
		when 'manager'
			[['Team members', User.active.where(:parent_id => User.current.id).count]]
		when 'workforce'
			[['Team utilization %', metrics.workforce_utilization_percent],
			 ['Overallocated', metrics.workforce_overallocated_count],
			 ['Open leave conflicts', metrics.workforce_leave_conflicts.size],
			 ['Overallocated in the next 4 weeks', metrics.workforce_overallocated.size]]
		when 'performance'
			[['Active appraisal cycles', metrics.performance_active_cycles.size],
			 ['Pending reviews', metrics.performance_pending_reviews.size],
			 ['KPI achievement %', metrics.performance_kpi_achievement],
			 ['Goal status counts', metrics.performance_goal_status_counts.map { |name, count| "#{name} #{count}" }.join(', ')],
			 ['Overdue appraisals', metrics.performance_overdue_review_rows.size],
			 ['Active improvement plans', metrics.performance_active_plans.size],
			 ['Pending salary recommendations', metrics.performance_pending_recommendations.size]]
		when 'recruitment'
			[['Open positions', metrics.recruitment_open_headcount],
			 ['Open requisitions', metrics.recruitment_open_requisitions.size],
			 ['Applications in progress', metrics.recruitment_active_applications.size],
			 ['Offers released', metrics.recruitment_offers_released],
			 ['Offers accepted', metrics.recruitment_offers_accepted],
			 ['Rejected applications', metrics.recruitment_rejected_count],
			 ['Average days to hire', metrics.recruitment_time_to_hire]]
		else
			[['My leave requests', WkLeaveReq.where(:user_id => User.current.id).count],
			 ['My payslips', WkPayslip.where(:user_id => User.current.id).count],
			 ['My open tasks', WkOnboardingTask.where(:user_id => User.current.id, :status => 'pending').count]]
		end

	end

	def dashboard_csv(kind, metrics)
		rows = dashboard_measures(kind, metrics)
		lines = [['measure', 'value'].to_csv]
		rows.each { |name, value| lines << [name, value].to_csv }
		lines.join
	end

	def parse_dashboard_date(value)
		return nil if value.blank?
		Date.parse(value.to_s)
	rescue ArgumentError
		nil
	end

	private

	def getGraphModule(path)
		Object.new.extend(("Wkdashboard::"+(File.basename(path, ".rb")).camelize).constantize)
	end
end