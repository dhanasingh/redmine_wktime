# frozen_string_literal: true

module WktimeMcp
  # Read-only tools of ERPmine's universal MCP endpoint. Each tool answers data
  # that the plugin computes for its own pages; nothing here writes. The token
  # is the only credential, so every tool limits the rows it returns.
  class Tools
    MAX_LIMIT = 100
    DEFAULT_LIMIT = 25
    DEFAULT_DAYS = 30

    LEAVE_STATUS_NAMES = {
      'N' => 'new', 'S' => 'submitted', 'A' => 'approved',
      'C' => 'cancelled', 'R' => 'rejected'
    }.freeze

    LEAD_STATUS_NAMES = {
      'N' => 'new', 'A' => 'assigned', 'IP' => 'in process', 'C' => 'converted',
      'RC' => 'recycled', 'L' => 'lost'
    }.freeze

    TOOLS = {
      'erpmine_dashboard_metrics' => {
        'description' => 'HR dashboard numbers for a period: head count, hires, exits, turnover, retention, payroll cost, gross/net salary, reimbursements to pay and the pending work queue.',
        'parameters' => {
          'type' => 'object',
          'properties' => {
            'from' => { 'type' => 'string', 'description' => 'Period start, YYYY-MM-DD (default 30 days ago)' },
            'to' => { 'type' => 'string', 'description' => 'Period end, YYYY-MM-DD (default today)' },
            'department_id' => { 'type' => 'integer', 'description' => 'Department enumeration id' },
            'location_id' => { 'type' => 'integer', 'description' => 'Location id' }
          }
        }
      },
      'erpmine_employees' => {
        'description' => 'Employee directory: id, login, name, e-mail, employee number, department, location and key dates. Read-only.',
        'parameters' => {
          'type' => 'object',
          'properties' => {
            'query' => { 'type' => 'string', 'description' => 'Match login, first/last name or employee number' },
            'status' => { 'type' => 'string', 'enum' => %w[active terminated all] },
            'limit' => { 'type' => 'integer', 'description' => 'Rows to return, max 100' }
          }
        }
      },
      'erpmine_leave_requests' => {
        'description' => 'Leave requests with employee, leave type, dates, days, status and reason.',
        'parameters' => {
          'type' => 'object',
          'properties' => {
            'status' => { 'type' => 'string', 'enum' => %w[N S A C R], 'description' => 'N new, S submitted, A approved, C cancelled, R rejected' },
            'user_id' => { 'type' => 'integer' },
            'from' => { 'type' => 'string', 'description' => 'Start date on or after, YYYY-MM-DD' },
            'to' => { 'type' => 'string', 'description' => 'End date on or before, YYYY-MM-DD' },
            'limit' => { 'type' => 'integer', 'description' => 'Rows to return, max 100' }
          }
        }
      },
      'erpmine_attendance' => {
        'description' => 'Attendance (clock in/out) entries in a date range with the total worked hours.',
        'parameters' => {
          'type' => 'object',
          'properties' => {
            'user_id' => { 'type' => 'integer' },
            'from' => { 'type' => 'string', 'description' => 'Start date, YYYY-MM-DD (default 30 days ago)' },
            'to' => { 'type' => 'string', 'description' => 'End date, YYYY-MM-DD (default today)' },
            'limit' => { 'type' => 'integer', 'description' => 'Rows to return, max 100' }
          }
        }
      },
      'erpmine_timesheets' => {
        'description' => 'Weekly timesheets (ERPmine time tracking): user, week start date, hours, approval status and submission date.',
        'parameters' => {
          'type' => 'object',
          'properties' => {
            'user_id' => { 'type' => 'integer' },
            'from' => { 'type' => 'string', 'description' => 'Week start on or after, YYYY-MM-DD' },
            'to' => { 'type' => 'string', 'description' => 'Week start on or before, YYYY-MM-DD' },
            'status' => { 'type' => 'string', 'description' => 'Timesheet status code' },
            'limit' => { 'type' => 'integer', 'description' => 'Rows to return, max 100' }
          }
        }
      },
      'erpmine_expense_reports' => {
        'description' => 'Expense reports with reference, title, employee, status, total and outstanding amount.',
        'parameters' => {
          'type' => 'object',
          'properties' => {
            'status' => { 'type' => 'string', 'enum' => %w[draft submitted approved rejected paid] },
            'user_id' => { 'type' => 'integer' },
            'limit' => { 'type' => 'integer', 'description' => 'Rows to return, max 100' }
          }
        }
      },
      'erpmine_payroll_summary' => {
        'description' => 'Payroll periods, runs and payslip totals (gross, deductions, net) for a date range.',
        'parameters' => {
          'type' => 'object',
          'properties' => {
            'from' => { 'type' => 'string', 'description' => 'Period start, YYYY-MM-DD (default start of current month)' },
            'to' => { 'type' => 'string', 'description' => 'Period end, YYYY-MM-DD (default today)' }
          }
        }
      },
      'erpmine_recruitment_pipeline' => {
        'description' => 'Recruitment requisitions and application counts per status (active, rejected, hired, withdrawn).',
        'parameters' => {
          'type' => 'object',
          'properties' => {
            'status' => { 'type' => 'string', 'enum' => %w[draft pending_approval open on_hold closed cancelled] },
            'limit' => { 'type' => 'integer', 'description' => 'Requisitions to return, max 100' }
          }
        }
      },
      'erpmine_performance_reviews' => {
        'description' => 'Performance review cycles with review counts per status and the number of overdue reviews.',
        'parameters' => {
          'type' => 'object',
          'properties' => {
            'cycle_id' => { 'type' => 'integer' },
            'limit' => { 'type' => 'integer', 'description' => 'Cycles to return, max 100' }
          }
        }
      },
      'erpmine_training_compliance' => {
        'description' => 'Training courses and assignment compliance: counts per assignment status and overdue assignments.',
        'parameters' => {
          'type' => 'object',
          'properties' => {
            'user_id' => { 'type' => 'integer' },
            'limit' => { 'type' => 'integer', 'description' => 'Assignments to return, max 100' }
          }
        }
      },
      'erpmine_public_holidays' => {
        'description' => 'Public holidays for a year, optionally for one location.',
        'parameters' => {
          'type' => 'object',
          'properties' => {
            'year' => { 'type' => 'integer', 'description' => 'Calendar year, default the current year' },
            'location_id' => { 'type' => 'integer' }
          }
        }
      },
      'erpmine_crm_pipeline' => {
        'description' => 'CRM pipeline totals: leads per status and opportunities per sales stage with their amounts.',
        'parameters' => {
          'type' => 'object',
          'properties' => {
            'limit' => { 'type' => 'integer', 'description' => 'Rows per list, max 100' }
          }
        }
      }
    }.freeze

    def self.definitions
      TOOLS.map do |name, spec|
        { 'name' => name, 'description' => spec['description'], 'inputSchema' => spec['parameters'] }
      end
    end

    def self.call(name, arguments)
      args = arguments.is_a?(Hash) ? arguments : {}
      case name.to_s
      when 'erpmine_dashboard_metrics' then dashboard_metrics(args)
      when 'erpmine_employees' then employees(args)
      when 'erpmine_leave_requests' then leave_requests(args)
      when 'erpmine_attendance' then attendance(args)
      when 'erpmine_timesheets' then timesheets(args)
      when 'erpmine_expense_reports' then expense_reports(args)
      when 'erpmine_payroll_summary' then payroll_summary(args)
      when 'erpmine_recruitment_pipeline' then recruitment_pipeline(args)
      when 'erpmine_performance_reviews' then performance_reviews(args)
      when 'erpmine_training_compliance' then training_compliance(args)
      when 'erpmine_public_holidays' then public_holidays(args)
      when 'erpmine_crm_pipeline' then crm_pipeline(args)
      else raise ArgumentError, "unknown tool #{name.inspect}"
      end
    end

    # ---- tools ---------------------------------------------------------------

    def self.dashboard_metrics(args)
      from = date_of(args['from'], Date.current - DEFAULT_DAYS)
      to = date_of(args['to'], Date.current)
      metrics = WkDashboardMetrics.new(:from => from, :to => to,
                                       :department_id => args_int(args, 'department_id'),
                                       :location_id => args_int(args, 'location_id'))
      {
        :from => from.iso8601, :to => to.iso8601,
        :headcount => metrics.headcount, :hires => metrics.hires, :exits => metrics.exits,
        :turnover_percent => metrics.turnover_percent,
        :retention_percent => metrics.retention_percent,
        :workforce_by_department => metrics.workforce_by_department.first,
        :payroll_cost => metrics.payroll_cost, :gross_salary => metrics.gross_salary,
        :net_salary => metrics.net_salary, :employee_deductions => metrics.employee_deductions,
        :employer_contributions => metrics.employer_contributions,
        :reimbursements_to_pay => metrics.reimbursements_to_pay,
        :approved_claims_to_pay => metrics.approved_claims_to_pay,
        :pending_leave_requests => metrics.pending_leave_requests,
        :pending_corrections => metrics.pending_corrections,
        :pending_timesheets => metrics.pending_timesheets,
        :pending_requisition_approvals => metrics.pending_requisition_approvals,
        :overdue_reviews => metrics.overdue_reviews,
        :open_requisitions => metrics.open_requisitions,
        :applications_in_pipeline => metrics.applications_in_pipeline
      }
    end

    def self.employees(args)
      status = args['status'].to_s.strip
      scope = WkUser.joins(:user).includes(:user, :department, :location)
      if status.empty? || status == 'active'
        scope = scope.where(:users => { :status => User::STATUS_ACTIVE })
                     .where('wk_users.termination_date IS NULL OR wk_users.termination_date > ?', Date.current)
      elsif status == 'terminated'
        scope = scope.where('wk_users.termination_date IS NOT NULL AND wk_users.termination_date <= ?', Date.current)
      end
      query = args['query'].to_s.strip.downcase
      unless query.empty?
        table = User.table_name
        needle = "%#{query}%"
        scope = scope.where(
          "LOWER(#{table}.login) LIKE :n OR LOWER(#{table}.firstname) LIKE :n OR " \
          "LOWER(#{table}.lastname) LIKE :n OR LOWER(COALESCE(wk_users.employee_id, '')) LIKE :n",
          :n => needle
        )
      end
      rows = scope.order("#{User.table_name}.id").limit(limit_of(args['limit'])).map do |wk|
        user = wk.user
        {
          :id => wk.user_id, :login => user&.login, :name => user&.name, :email => user&.mail,
          :employee_number => wk.employee_id, :department => wk.department&.name,
          :location => wk.location&.name, :join_date => wk.join_date,
          :termination_date => wk.termination_date
        }
      end
      { :count => rows.size, :employees => rows }
    end

    def self.leave_requests(args)
      scope = WkLeaveReq.includes(:user, :leave_type).order(:start_date => :desc, :id => :desc)
      scope = scope.where(:user_id => args_int(args, 'user_id')) if args_int(args, 'user_id')
      code = args['status'].to_s.strip.upcase
      scope = scope.where(:status => code) unless code.empty?
      from = date_of(args['from'], nil)
      to = date_of(args['to'], nil)
      scope = scope.where('wk_leave_reqs.start_date >= ?', from) if from
      scope = scope.where('wk_leave_reqs.end_date <= ?', to) if to
      rows = scope.limit(limit_of(args['limit'])).map do |req|
        days = req.start_date && req.end_date ? (req.end_date - req.start_date).to_i + 1 : nil
        {
          :id => req.id, :user_id => req.user_id, :employee => req.user&.name,
          :leave_type => req.leave_type&.subject, :start_date => req.start_date,
          :end_date => req.end_date, :days => days, :status => req.status,
          :status_name => LEAVE_STATUS_NAMES[req.status.to_s],
          :reason => req.leave_reasons
        }
      end
      { :count => rows.size, :leave_requests => rows }
    end

    def self.attendance(args)
      from = date_of(args['from'], Date.current - DEFAULT_DAYS)
      to = date_of(args['to'], Date.current)
      scope = WkAttendance.includes(:user).where(:start_time => from.beginning_of_day..to.end_of_day)
      scope = scope.where(:user_id => args_int(args, 'user_id')) if args_int(args, 'user_id')
      entries = scope.order(:start_time).to_a
      rows = entries.first(limit_of(args['limit'])).map do |entry|
        {
          :id => entry.id, :user_id => entry.user_id, :employee => entry.user&.name,
          :start_time => entry.start_time, :end_time => entry.end_time,
          :hours => entry.hours.to_f.round(2)
        }
      end
      { :from => from.iso8601, :to => to.iso8601, :count => entries.size,
        :total_hours => entries.sum { |entry| entry.hours.to_f }.round(2),
        :entries => rows }
    end

    def self.timesheets(args)
      scope = Wktime.includes(:user).order(:begin_date => :desc, :id => :desc)
      scope = scope.where(:user_id => args_int(args, 'user_id')) if args_int(args, 'user_id')
      from = date_of(args['from'], nil)
      to = date_of(args['to'], nil)
      scope = scope.where('wktimes.begin_date >= ?', from) if from
      scope = scope.where('wktimes.begin_date <= ?', to) if to
      code = args['status'].to_s.strip
      scope = scope.where(:status => code) unless code.empty?
      rows = scope.limit(limit_of(args['limit'])).map do |sheet|
        {
          :id => sheet.id, :user_id => sheet.user_id, :employee => sheet.user&.name,
          :begin_date => sheet.begin_date, :hours => sheet.hours.to_f,
          :status => sheet.status, :submitted_on => sheet.submitted_on
        }
      end
      { :count => rows.size, :timesheets => rows }
    end

    def self.expense_reports(args)
      scope = WkExpenseReport.includes(:user).order(:id => :desc)
      status = args['status'].to_s.strip
      scope = scope.where(:status => status) unless status.empty?
      scope = scope.where(:user_id => args_int(args, 'user_id')) if args_int(args, 'user_id')
      rows = scope.limit(limit_of(args['limit'])).map do |report|
        {
          :id => report.id, :reference => report.reference, :title => report.title,
          :user_id => report.user_id, :employee => report.user&.name,
          :status => report.status, :total => report.total.to_f,
          :outstanding => report.outstanding.to_f, :created_at => report.created_at
        }
      end
      { :count => rows.size, :expense_reports => rows }
    end

    def self.payroll_summary(args)
      from = date_of(args['from'], Date.current.beginning_of_month)
      to = date_of(args['to'], Date.current)
      periods = WkPayrollPeriod.where('starts_on <= ? AND ends_on >= ?', to, from).order(:starts_on).to_a
      period_names = periods.map(&:name)
      payslips = WkPayslip.where(:period_name => period_names)
      runs = WkPayrollRun.where(:period_id => periods.map(&:id)).order(:id).to_a
      {
        :from => from.iso8601, :to => to.iso8601,
        :periods => periods.map do |period|
          { :id => period.id, :name => period.name, :starts_on => period.starts_on,
            :ends_on => period.ends_on, :status => period.status }
        end,
        :runs => runs.map do |run|
          { :id => run.id, :period_id => run.period_id, :status => run.status,
            :employee_count => run.employee_count, :total_gross => run.total_gross.to_f,
            :total_net => run.total_net.to_f }
        end,
        :payslip_count => payslips.count,
        :gross_total => payslips.sum(:gross).to_f,
        :deductions_total => payslips.sum(:deductions).to_f,
        :net_total => payslips.sum(:net).to_f
      }
    end

    def self.recruitment_pipeline(args)
      scope = WkRecruitmentRequisition.order(:id => :desc)
      status = args['status'].to_s.strip
      scope = scope.where(:status => status) unless status.empty?
      requisitions = scope.limit(limit_of(args['limit'])).to_a
      {
        :requisition_count => scope.count,
        :applications_by_status => WkRecruitmentApplication.group(:status).count,
        :requisitions => requisitions.map do |requisition|
          { :id => requisition.id, :title => requisition.title, :reference => requisition.reference,
            :status => requisition.status, :headcount => requisition.headcount,
            :department => requisition.department&.name, :location => requisition.location&.name,
            :target_start => requisition.target_start,
            :applications => requisition.applications.count }
        end
      }
    end

    def self.performance_reviews(args)
      cycles = WkPerformanceCycle.order(:starts_on => :desc).to_a
      cycle_id = args_int(args, 'cycle_id')
      cycles = cycles.select { |cycle| cycle.id == cycle_id } if cycle_id
      reviews = WkPerformanceReview.all
      reviews = reviews.where(:cycle_id => cycle_id) if cycle_id
      {
        :review_count => reviews.count,
        :reviews_by_status => reviews.group(:status).count,
        :overdue_reviews => WkPerformanceReview.where('due_on IS NOT NULL AND due_on < ?', Date.current).count,
        :cycles => cycles.first(limit_of(args['limit'])).map do |cycle|
          { :id => cycle.id, :name => cycle.name, :starts_on => cycle.starts_on,
            :ends_on => cycle.ends_on, :status => cycle.status,
            :reviews => WkPerformanceReview.where(:cycle_id => cycle.id).count,
            :assessed => cycle.respond_to?(:assessed_count) ? cycle.assessed_count : nil }
        end
      }
    end

    def self.training_compliance(args)
      assignments = WkTrainingAssignment.all
      user_id = args_int(args, 'user_id')
      assignments = assignments.where(:user_id => user_id) if user_id
      overdue = assignments.where.not(:status => 'completed')
                           .where('due_date IS NOT NULL AND due_date < ?', Date.current).count
      {
        :training_count => WkTraining.count,
        :assignment_count => assignments.count,
        :assignments_by_status => assignments.group(:status).count,
        :overdue_assignments => overdue,
        :assignments => assignments.includes(:user, :training).order(:due_date).limit(limit_of(args['limit'])).map do |assignment|
          { :id => assignment.id, :employee => assignment.user&.name,
            :training => assignment.training&.name, :status => assignment.status,
            :assigned_on => assignment.assigned_on, :due_date => assignment.due_date,
            :completed_on => assignment.completed_on }
        end
      }
    end

    def self.public_holidays(args)
      year = args_int(args, 'year') || Date.current.year
      scope = WkPublicHoliday.where(:holiday_date => Date.new(year, 1, 1)..Date.new(year, 12, 31))
      location_id = args_int(args, 'location_id')
      scope = scope.where(:location_id => location_id) if location_id
      {
        :year => year,
        :holidays => scope.order(:holiday_date).map do |holiday|
          { :id => holiday.id, :date => holiday.holiday_date, :name => holiday.description,
            :location => holiday.location&.name, :optional => holiday.is_optional }
        end
      }
    end

    def self.crm_pipeline(args)
      limit = limit_of(args['limit'])
      leads = WkLead.group(:status).count
      opportunities = WkOpportunity.order(:close_date).limit(limit).to_a
      {
        :leads_by_status => leads.map { |code, count|
          { :status => code, :name => LEAD_STATUS_NAMES[code.to_s], :count => count }
        },
        :opportunity_count => WkOpportunity.count,
        :opportunity_total_amount => WkOpportunity.sum(:amount).to_f,
        :opportunities => opportunities.map do |opportunity|
          { :id => opportunity.id, :name => opportunity.name, :amount => opportunity.amount.to_f,
            :close_date => opportunity.close_date, :probability => opportunity.probability }
        end
      }
    end

    # ---- helpers -------------------------------------------------------------

    def self.limit_of(value)
      number = value.to_i
      number = DEFAULT_LIMIT if number <= 0
      [number, MAX_LIMIT].min
    end

    def self.args_int(args, key)
      value = args[key]
      return nil if value.nil? || value.to_s.strip.empty?
      number = value.to_i
      number.positive? ? number : nil
    end

    def self.date_of(value, default)
      text = value.to_s.strip
      return default if text.empty?
      Date.parse(text)
    rescue ArgumentError
      default
    end
  end
end
