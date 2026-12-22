# Numbers behind the role dashboards (Executive, Finance and payroll, HR admin,
# HR operations, My team, My dashboard). Every figure is read from the tables
# the rest of the HR module writes, so a dashboard never shows a stored copy
# that can drift from the underlying records.
class WkDashboardMetrics
  attr_reader :from, :to, :department_id, :location_id, :employment_status, :currency, :payroll_period_id,
              :position_id, :employment_type, :legal_entity_id

  def initialize(from:, to:, department_id: nil, location_id: nil, employment_status: nil, currency: nil,
                 payroll_period_id: nil, position_id: nil, employment_type: nil, legal_entity_id: nil)
    @from = from
    @to = to
    @department_id = department_id.presence
    @location_id = location_id.presence
    @employment_status = employment_status.presence
    @currency = currency.presence
    @payroll_period_id = payroll_period_id.presence
    @position_id = position_id.presence
    @employment_type = employment_type.presence
    @legal_entity_id = legal_entity_id.presence
  end

  # ---- Workforce ----

  def employee_scope
    scope = WkUser.joins(:user).where(:users => { :status => User::STATUS_ACTIVE })
    scope = scope.where(:department_id => department_id) if department_id
    scope = scope.where(:location_id => location_id) if location_id
    scope = scope.where(:position_id => position_id) if position_id
    scope = scope.where(:employment_type => employment_type) if employment_type
    scope = scope.where(:legal_entity_id => legal_entity_id) if legal_entity_id
    # Employment status is read from the termination date: exited inside the
    # period, or still employed at its end.
    if employment_status == 'exited'
      scope = scope.where('termination_date IS NOT NULL AND termination_date >= ? AND termination_date <= ?', from, to)
    elsif employment_status == 'active'
      scope = scope.where('termination_date IS NULL OR termination_date > ?', to)
    end
    scope
  end

  def headcount
    headcount_at(to)
  end

  def headcount_at(date)
    employee_scope.where('join_date IS NULL OR join_date <= ?', date)
                  .where('termination_date IS NULL OR termination_date > ?', date)
                  .count
  end

  def exits
    employee_scope.where(:termination_date => from..to).count
  end

  def hires
    employee_scope.where(:join_date => from..to).count
  end

  # Exits as a percentage of the average head count over the period.
  def turnover_percent
    average = (headcount_at(from) + headcount_at(to)) / 2.0
    return 0.0 if average <= 0
    ((exits / average) * 100).round(1)
  end

  # Employees employed at the start who are still employed at the end.
  def retention_percent
    started = start_headcount
    return 0.0 if started <= 0
    ((retained.to_f / started) * 100).round(1)
  end

  # Head count at the start of the period, and how many of those are still
  # employed at the end of it.
  def start_headcount
    headcount_at(from)
  end

  def retained
    employee_scope.where('join_date IS NULL OR join_date <= ?', from)
                  .where('termination_date IS NULL OR termination_date > ?', to)
                  .count
  end

  def headcount_trend
    months = month_starts
    months.map { |month| [month, headcount_at(month.end_of_month > to ? to : month.end_of_month)] }
  end

  def workforce_by_department(limit = 6)
    counts = Hash.new(0)
    employee_scope.pluck(:department_id).each { |id| counts[id] += 1 }
    total = counts.values.sum
    rows = counts.map do |id, count|
      enumeration = id.present? ? WkCrmEnumeration.where(:id => id).pluck(:name).first : nil
      [enumeration || 'Unassigned', count]
    end.sort_by { |_, count| -count }
    largest = rows.first(limit)
    rest = rows.drop(limit)
    largest << ["Other (small groups)", rest.sum { |_, count| count }] if rest.any?
    [largest, total]
  end

  def salary_trend
    months = month_starts
    months.map do |month|
      total = WkSalary.where(:salary_date => month.beginning_of_month..month.end_of_month).sum(:amount).to_f
      [month, total]
    end
  end

  # ---- Payroll and expenses ----

  def period_names
    WkPayrollPeriod.where('starts_on <= ? AND ends_on >= ?', to, from).pluck(:name)
  end

  def payroll_period_name
    return nil if payroll_period_id.blank?
    WkPayrollPeriod.where(:id => payroll_period_id).pluck(:name).first
  end

  def payslips
    scope = WkPayslip.where(:period_name => payroll_period_name.presence ? [payroll_period_name] : period_names)
    scope = scope.where(:currency => currency) if currency.present?
    scope
  end

  def payroll_cost
    gross = payslips.sum(:gross).to_f
    employer = WkPayslipLine.where(:kind => 'employer', :payslip_id => payslips.pluck(:id)).sum(:amount).to_f
    gross + employer
  end

  def gross_salary
    payslips.sum(:gross).to_f
  end

  def net_salary
    payslips.sum(:net).to_f
  end

  def employee_deductions
    payslips.sum(:deductions).to_f
  end

  def employer_contributions
    WkPayslipLine.where(:kind => 'employer', :payslip_id => payslips.pluck(:id)).sum(:amount).to_f
  end

  # Approved claims that have not been paid out yet: the outstanding amount of
  # the approved expense reports.
  def reimbursements_to_pay
    WkExpenseReport.where(:status => 'approved').sum(:outstanding).to_f
  end

  def approved_claims_to_pay
    WkExpenseReport.where(:status => 'approved').count
  end

  # The scraped status words for the run lifecycle: a run being processed has
  # been calculated, a completed run has been paid out.
  RUN_STATUS_LABELS = { 'draft' => :label_wk_run_status_draft, 'processing' => :label_wk_run_status_calculated,
                        'completed' => :label_wk_run_status_paid, 'cancelled' => :label_wk_run_status_cancelled }.freeze

  def payroll_runs_by_status
    counts = WkPayrollRun.group(:status).count
    counts.map { |status, count| [I18n.t(RUN_STATUS_LABELS[status.to_s] || :label_wk_run_status_draft), count] }
          .sort_by { |_, count| -count }
  end

  def payroll_runs_waiting
    WkPayrollRun.where(:status => 'calculated').order(:id).to_a
  end

  # ---- HR operations ----

  def pending_leave_requests
    WkLeaveReq.where(:status => 'N').count
  end

  def pending_corrections
    WkAttendanceCorrection.where(:state => 'pending').count
  end

  def pending_timesheets
    WkTimesheetRequest.where(:state => 'pending').count
  end

  def pending_requisition_approvals
    WkRecruitmentApproval.where(:status => 'pending').count
  end

  def overdue_reviews
    WkPerformanceReview.where('due_on IS NOT NULL AND due_on < ?', Date.current).count
  end

  def overdue_checklist_tasks
    WkOnboardingTask.where(:status => 'pending').where('due_date IS NOT NULL AND due_date < ?', Date.current).count
  end

  # Onboarding progress per employee: [name + kind, done, total] in the order
  # of the biggest open checklists.
  def onboarding_progress_rows
    tasks = WkOnboardingTask.all.to_a
    rows = tasks.group_by(&:user_id).filter_map do |user_id, owner_tasks|
      done = owner_tasks.count { |r| r.status == 'completed' }
      total = owner_tasks.size
      next if total.zero?
      kind = owner_tasks.first.category.to_s == 'offboarding' ? I18n.t(:label_wk_onboarding_kind_offboarding) : I18n.t(:label_wk_onboarding_kind_onboarding)
      user_name = User.where(:id => user_id).pluck(:firstname, :lastname).first
      name = user_name.present? ? user_name.join(' ').strip : user_id.to_s
      { :label => "#{name} · #{kind}", :done => done, :total => total, :user_id => user_id, :open => done < total }
    end
    rows.sort_by { |r| [r[:open] ? 0 : 1, r[:label]] }
  end

  def completed_checklist_tasks
    WkOnboardingTask.where(:status => 'completed').count
  end

  def open_checklist_tasks
    WkOnboardingTask.where(:status => 'pending').count
  end

  def expiring_documents(days = 30)
    WkHrDocument.where(:expires_on => Date.current..(Date.current + days)).count
  end

  def upcoming_holidays(limit = 5)
    WkPublicHoliday.where('holiday_date >= ?', Date.current).order(:holiday_date).limit(limit).to_a
  end

  # Work anniversaries of the next days, as the dashboard events calendar
  # shows them next to the holidays.
  def upcoming_anniversary_rows(days = 30)
    from = Date.current
    to = from + days
    WkUser.includes(:user).to_a.filter_map do |wk|
      join_on = wk.join_date.present? ? wk.join_date.to_date : nil
      next if join_on.nil?
      month = join_on.month
      day = join_on.day
      next unless Date.valid_date?(from.year, month, day)
      occurrence = Date.new(from.year, month, day)
      occurrence = Date.new(from.year + 1, month, day) if occurrence < from && Date.valid_date?(from.year + 1, month, day)
      next if occurrence < from || occurrence > to
      { :name => wk.user&.name.to_s, :user_id => wk.user_id, :date => occurrence }
    end.sort_by { |row| row[:date] }
  end

  def announcements_awaiting_acknowledgement
    WkAnnouncement.where(:requires_acknowledgement => true).count
  end

  # ---- Recruitment ----

  def open_requisitions
    WkRecruitmentRequisition.where(:status => 'open').count
  end

  def applications_in_pipeline
    WkRecruitmentApplication.where(:status => 'active').count
  end

  def hires_in_period
    WkRecruitmentApplication.where(:status => 'hired').where(:updated_at => from.beginning_of_day..to.end_of_day).count
  end

  # ---- Scrap card data: HR admin / HR operations ----

  # Employees split into the scraped two rows: on probation (a probation end
  # date still ahead) and everyone else who is active.
  def workforce_status_counts
    on_probation = employee_scope.where('wk_users.probation_end_date >= ?', Date.current).distinct.count(:user_id)
    { I18n.t(:label_wk_employment_active) => headcount - on_probation,
      I18n.t(:label_wk_on_probation) => on_probation }
  end

  def leave_status_counts
    { 'Pending' => WkLeaveReq.where(:status => 'N').count, 'Approved' => WkLeaveReq.where(:status => 'A').count,
      'Cancelled' => WkLeaveReq.where(:status => 'C').count, 'Rejected' => WkLeaveReq.where(:status => 'R').count }
  end

  def leave_today_rows(limit = nil)
    leaves = WkLeaveReq.where(:status => 'A')
                       .where('start_date <= ? AND end_date >= ?', Date.current.end_of_day, Date.current.beginning_of_day)
                       .includes(:user).order(:id).to_a
    leaves = leaves.first(limit) if limit
    leaves.map { |l| { :employee => l.user&.name.to_s, :from => l.start_date.to_date, :to => l.end_date.to_date } }
  end

  def workforce_gender_counts
    ids = employee_scope.distinct.pluck(:user_id)
    WkUser.where(:user_id => ids).group(:gender).count
          .map { |gender, count| [gender.to_s.presence || 'Not set', count] }.sort_by { |_, count| -count }
  end

  # Employees whose joining date (or birth date) falls in the current month.
  def anniversary_rows(kind = :join, limit = nil, user_ids = nil)
    ids = user_ids || employee_scope.distinct.pluck(:user_id)
    users = User.where(:id => ids).order(:firstname, :lastname).to_a
    dates = WkUser.where(:user_id => ids).pluck(:user_id, :join_date, :birth_date)
                  .each_with_object({}) { |(id, join_on, birth_on), out| out[id] = kind == :join ? join_on : birth_on }
    month = Date.current.month
    rows = users.filter_map do |user|
      date = dates[user.id]
      next if date.nil? || date.month != month
      { :name => user.name, :date => date, :day => date.day }
    end.sort_by { |row| row[:day] }
    limit ? rows.first(limit) : rows
  end

  def recent_activity_rows(limit = 5, user_ids = nil)
    scope = WkHrAuditLog.recent
    scope = scope.where(:employee_id => user_ids) if user_ids
    logs = scope.limit(limit).to_a
    names = User.where(:id => logs.map(&:employee_id).compact.uniq).pluck(:id, :firstname, :lastname)
                .each_with_object({}) { |(id, first, last), out| out[id] = "#{first} #{last}".strip }
    actors = User.where(:id => logs.map(&:user_id).compact.uniq).pluck(:id, :firstname, :lastname)
                 .each_with_object({}) { |(id, first, last), out| out[id] = "#{first} #{last}".strip }
    logs.map do |log|
      { :action => log.action.to_s, :at => log.occurred_at, :details => log.details.to_s,
        :employee => names[log.employee_id], :actor => actors[log.user_id] }
    end
  end

  # The approval queue of the dashboard: expense claims and leave requests
  # waiting for a decision, with the overdue flag of the scraped list.
  def pending_approval_rows(limit = 5)
    today = Date.current
    rows = []
    WkExpenseReport.where(:status => 'submitted').order(:id).to_a.each do |claim|
      rows << { :title => "#{claim.reference} #{claim.title}".strip, :kind => I18n.t(:label_wk_expense_claim),
                :url => { :controller => 'wkexpense', :action => 'index', :id => claim.id },
                :overdue => claim.created_at.present? && claim.created_at.to_date < today - 7 }
    end
    WkLeaveReq.where(:status => 'N').order(:id).to_a.each do |leave|
      rows << { :title => "#{leave.user&.name} #{leave.start_date}..#{leave.end_date}", :kind => I18n.t(:label_wk_leave_request),
                :url => { :controller => 'wkleaverequest', :action => 'approvals' },
                :overdue => leave.start_date.present? && leave.start_date.to_date < today }
    end
    rows = rows.sort_by { |row| row[:overdue] ? 0 : 1 }.first(limit)
    rows
  end

  # Work anniversaries of the next days with the years served, as the calendar
  # card of the employee directory shows them.
  def work_anniversary_rows(days = 30, limit = nil)
    from = Date.current
    to = from + days
    rows = WkUser.includes(:user).to_a.filter_map do |wk|
      join_on = wk.join_date.present? ? wk.join_date.to_date : nil
      next if join_on.nil?
      next unless Date.valid_date?(from.year, join_on.month, join_on.day)
      occurrence = Date.new(from.year, join_on.month, join_on.day)
      occurrence = Date.new(from.year + 1, join_on.month, join_on.day) if occurrence < from && Date.valid_date?(from.year + 1, join_on.month, join_on.day)
      next if occurrence < from || occurrence > to
      { :name => wk.user&.name.to_s, :user_id => wk.user_id, :date => occurrence,
        :years => occurrence.year - join_on.year }
    end.sort_by { |row| row[:date] }
    limit ? rows.first(limit) : rows
  end

  # The scraped recruitment funnel: the pipeline stages, then the rejected
  # count and the hires of the year.
  def recruitment_funnel_rows
    rows = recruitment_pipeline.map { |row| [row[:name], row[:count]] }
    rows << [I18n.t(:label_wk_rejected), recruitment_rejected_count]
    rows << [I18n.t(:label_wk_hired_this_year), hires_this_year]
    rows
  end

  def hires_this_year
    recruitment_applications.count { |a| a.status == 'hired' && a.updated_at.present? && a.updated_at.to_date.year == Date.current.year }
  end

  def open_conflicts_rows(limit = nil)
    rows = WkWorkforceConflict.open.includes(:employee, :project).order(:id).to_a
    rows = rows.first(limit) if limit
    rows.map do |c|
      { :employee => c.employee&.name.to_s, :kind => c.kind.to_s, :severity => c.severity.to_s,
        :project => c.project&.name.to_s }
    end
  end

  def offboarding_task_count
    WkOnboardingTask.where(:status => 'pending').where('LOWER(category) = ?', 'offboarding').count
  end

  # Contracts running out: the employment contract end date (wk_users
  # .contract_end_date), not the termination date.
  def expiring_contract_rows(days = 90, limit = nil)
    until_date = Date.current + days
    WkUser.where('contract_end_date >= ? AND contract_end_date <= ?', Date.current, until_date)
          .includes(:user).order(:contract_end_date).limit(limit || 50).to_a.map do |wk|
      { :employee => wk.user&.name.to_s, :date => wk.contract_end_date }
    end
  end

  def expiring_contracts_count(days = 90)
    expiring_contract_rows(days).size
  end

  def incomplete_profiles_count
    incomplete_profile_rows.size
  end

  def incomplete_profile_rows(limit = nil)
    rows = WkUser.includes(:user).reject do |wk|
      wk.department_id.present? && wk.location_id.present? && wk.join_date.present? && wk.birth_date.present?
    end
    rows = rows.first(limit) if limit
    rows.map do |wk|
      missing = []
      missing << 'department' if wk.department_id.blank?
      missing << 'location' if wk.location_id.blank?
      missing << 'join date' if wk.join_date.blank?
      missing << 'birth date' if wk.birth_date.blank?
      { :user_id => wk.user_id, :employee => wk.user&.name.to_s, :missing => missing.join(', ') }
    end
  end

  def holiday_overview
    year = Date.current.year
    { :year => year, :count => WkPublicHoliday.where(:holiday_date => Date.new(year, 1, 1)..Date.new(year, 12, 31)).count,
      :next_date => WkPublicHoliday.where('holiday_date >= ?', Date.current).order(:holiday_date).limit(1).pluck(:holiday_date).first }
  end

  # ---- Scrap card data: executive / finance ----

  def headcount_growth_percent
    start_count = headcount_at(from).to_i
    start_count.zero? ? nil : ((headcount.to_i - start_count).to_f / start_count * 100.0).round(1)
  end

  def average_rating(scope = nil)
    reviews = scope || WkPerformanceReview.all
    ratings = reviews.where.not(:rating => nil).pluck(:rating).map(&:to_f)
    ratings.empty? ? nil : (ratings.sum / ratings.size).round(2)
  end

  def expense_by_month
    month_starts.map do |month|
      [month, WkExpenseEntry.where(:spent_on => month..month.end_of_month).sum(:amount).to_f]
    end
  end

  def leave_days_by_month
    month_starts.map do |month|
      days = WkLeaveReq.where(:status => 'A')
                       .where('start_date <= ? AND end_date >= ?', month.end_of_month.end_of_day, month.beginning_of_day)
                       .to_a.sum do |l|
        first_day = [l.start_date.to_date, month].max
        last_day = [l.end_date.to_date, month.end_of_month].min
        last_day < first_day ? 0 : (last_day - first_day).to_i + 1
      end
      [month, days]
    end
  end

  def payslips_by_status
    WkPayslip.group(:status).count.map { |status, count| [status.to_s.capitalize, count] }.sort_by { |_, count| -count }
  end

  # [period, gross pay, net pay, employer contributions] per payroll run.
  def payroll_cost_by_period(limit = 12)
    runs = WkPayrollRun.includes(:period).order(:period_id).to_a.last(limit)
    runs.map do |run|
      slips = WkPayslip.where(:payroll_run_id => run.id)
      employer = WkPayslipLine.where(:kind => 'employer', :payslip_id => slips.pluck(:id)).sum(:amount).to_f
      [run.period&.name.to_s, run.total_gross.to_f.round(2), run.total_net.to_f.round(2), employer.round(2)]
    end
  end

  # Expense claims per month by status: waiting for approval, approved to pay,
  # paid, rejected.
  def expense_status_by_month
    month_starts.map do |month|
      rows = WkExpenseReport.where(:created_at => month.beginning_of_day..month.end_of_month.end_of_day).to_a
      [month, rows.count { |r| r.status == 'submitted' }, rows.count { |r| r.status == 'approved' },
       rows.count { |r| r.status == 'paid' }, rows.count { |r| r.status == 'rejected' }]
    end
  end

  def payroll_cost_by_department
    rows = payslips.includes(:user).to_a
    return [] if rows.empty?
    dept = WkUser.where(:user_id => rows.map(&:user_id).uniq).pluck(:user_id, :department_id).to_h
    names = WkCrmEnumeration.where(:id => dept.values.compact.uniq).pluck(:id, :name).to_h
    rows.group_by { |p| names[dept[p.user_id]] || 'Unassigned' }.map do |name, list|
      [name, list.sum { |p| p.gross.to_f }.round(2)]
    end.sort_by { |_, total| -total }
  end

  # The warning lines of the payroll exceptions card: the employee groups that
  # block a payroll run.
  def payroll_exception_alerts
    employees = User.active.to_a
    assigned_ids = WkPayrollAssignment.current.pluck(:user_id).uniq
    identifier_ids = WkPayrollIdentifier.distinct.pluck(:user_id)
    alerts = []
    without_group = employees.count { |u| !assigned_ids.include?(u.id) }
    alerts << [I18n.t(:label_wk_exception_no_payroll_group, :count => without_group), { :controller => 'wkpayrolladmin', :action => 'groups' }] if without_group.positive?
    without_identifier = employees.count { |u| !identifier_ids.include?(u.id) }
    alerts << [I18n.t(:label_wk_exception_no_payroll_id, :count => without_identifier), { :controller => 'wkpayroll', :action => 'index' }] if without_identifier.positive?
    bad_payslips = WkPayslip.where('net <= 0 OR gross <= 0').count
    alerts << [I18n.t(:label_wk_exception_zero_payslip, :count => bad_payslips), { :controller => 'wkpayrolladmin', :action => 'payslips' }] if bad_payslips.positive?
    alerts
  end

  def payroll_exception_rows(limit = nil)
    rows = WkPayslip.where('net <= 0 OR gross <= 0').includes(:user).order(:id).to_a
    rows = rows.first(limit) if limit
    rows.map { |p| { :employee => p.user&.name.to_s, :period => p.period_name.to_s, :gross => p.gross.to_f, :net => p.net.to_f } }
  end

  def salary_revision_rows(limit = nil)
    rows = WkSalary.where(:salary_date => from..to).order(:salary_date => :desc).limit(limit || 20).to_a
    rows.map { |s| { :employee => s.user&.name.to_s, :date => s.salary_date, :amount => s.amount.to_f } }
  end

  # ---- Scrap card data: manager (current user's direct reports) ----

  # The current user's direct reports, narrowed by the department and location
  # filters of the page.
  def team_user_ids
    ids = User.active.where(:parent_id => User.current.id).pluck(:id)
    return ids if department_id.blank? && location_id.blank?
    scope = WkUser.where(:user_id => ids)
    if department_id.present?
      depts = [department_id.to_i] + WkCrmEnumeration.where(:department_id => department_id.to_i).pluck(:id)
      scope = scope.where(:department_id => depts)
    end
    scope = scope.where(:location_id => location_id) if location_id.present?
    scope.pluck(:user_id)
  end

  def team_availability_rows(limit = nil)
    ids = team_user_ids
    return [] if ids.empty?
    from_date = Date.current.beginning_of_week
    to_date = Date.current.end_of_week
    rows = WkPlannerCapacity.summary(from_date, to_date, :user_ids => ids)[:rows]
    names = workforce_user_names(ids)
    out = rows.map do |r|
      { :name => names[r[:user_id]].to_s, :utilization => r[:utilization], :free => r[:remaining].to_f.round(2) }
    end.sort_by { |r| r[:utilization] }
    limit ? out.first(limit) : out
  end

  def team_pending_leave_rows(limit = nil)
    rows = WkLeaveReq.where(:user_id => team_user_ids, :status => 'N').includes(:user).order(:start_date).to_a
    rows = rows.first(limit) if limit
    rows.map { |l| { :employee => l.user&.name.to_s, :from => l.start_date.to_date, :to => l.end_date.to_date } }
  end

  def team_pending_expense_rows(limit = nil)
    rows = WkExpenseReport.where(:user_id => team_user_ids, :status => 'submitted').includes(:user).order(:id).to_a
    rows = rows.first(limit) if limit
    rows.map { |r| { :employee => r.user&.name.to_s, :title => r.title.to_s, :total => r.total.to_f } }
  end

  def team_joiners_this_month
    ids = team_user_ids
    return 0 if ids.empty?
    WkUser.where(:user_id => ids).where(:join_date => Date.current.beginning_of_month..Date.current.end_of_month).count
  end

  # Direct reports = employees whose parent is the signed in user.
  def team_direct_report_count
    User.where(:parent_id => User.current.id).count
  end

  # Onboarding progress of the team members, in the same rows shape as the
  # HR admin card.
  def team_onboarding_progress_rows
    ids = team_user_ids
    onboarding_progress_rows.select { |row| ids.include?(row[:user_id]) }
  end

  # The scrap shows a "not configured" state when nobody has a birthday stored.
  def team_birthdays_configured?
    ids = team_user_ids
    return false if ids.empty?
    WkUser.where(:user_id => ids).where.not(:birth_date => nil).exists?
  end

  def team_work_anniversary_rows(days = 30, limit = nil)
    rows = work_anniversary_rows(days)
    ids = team_user_ids
    rows = rows.select { |row| ids.include?(row[:user_id]) }
    limit ? rows.first(limit) : rows
  end

  def team_open_reviews
    WkPerformanceReview.where(:employee_id => team_user_ids).where.not(:status => 'acknowledged')
  end

  def team_leave_calendar_rows(days = 30, limit = nil)
    rows = WkLeaveReq.where(:user_id => team_user_ids, :status => 'A')
                     .where('start_date <= ? AND end_date >= ?', (Date.current + days).end_of_day, Date.current.beginning_of_day)
                     .includes(:user).order(:start_date).to_a
    rows = rows.first(limit) if limit
    rows.map { |l| { :employee => l.user&.name.to_s, :from => l.start_date.to_date, :to => l.end_date.to_date } }
  end

  def team_attendance_today
    ids = team_user_ids
    return 0 if ids.empty?
    WkAttendance.where(:user_id => ids, :start_time => Date.current.beginning_of_day..Date.current.end_of_day).count
  end

  def team_goal_progress_rows(limit = nil)
    goals = WkPerformanceGoal.where(:employee_id => team_user_ids).includes(:employee).to_a
    rows = goals.map { |g| { :employee => g.employee&.name.to_s, :title => g.title.to_s, :progress => g.progress.to_i } }
    rows = rows.first(limit) if limit
    rows
  end

  def team_pending_tasks
    WkOnboardingTask.where(:user_id => team_user_ids, :status => 'pending')
  end

  # ---- Scrap card data: my dashboard (current user) ----

  def my_wk_user
    WkUser.find_by(:user_id => User.current.id)
  end

  # [leave type, available, used] — the scraped Category / Available / Used.
  def my_leave_balances
    WkLeaveLedgerEntry.where(:user_id => User.current.id).includes(:leave_type).to_a
                      .group_by(&:leave_type_id).map do |leave_type_id, entries|
      entitled = entries.select { |e| e.entry_type == 'entitlement' }.sum { |e| e.days.to_f }
      taken = entries.select { |e| e.entry_type == 'taken' }.sum { |e| e.days.to_f }
      [entries.first.leave_type&.subject.to_s.presence || leave_type_fallback(leave_type_id),
       (entitled - taken).round(2), taken.round(2)]
    end
  end

  def leave_type_fallback(leave_type_id)
    I18n.t(:label_wk_leave_type_fallback, :id => leave_type_id)
  end

  def my_pending_leave
    WkLeaveReq.where(:user_id => User.current.id, :status => 'N')
  end

  def my_attendance_month
    WkAttendance.where(:user_id => User.current.id,
                       :start_time => Date.current.beginning_of_month.beginning_of_day..Date.current.end_of_month.end_of_day).count
  end

  # Hours logged this month, and the hours the employee's working calendar
  # expects for the month — the scraped "0 h of 104.0 h expected this month".
  def my_attendance_hours_month
    WkAttendance.where(:user_id => User.current.id,
                       :start_time => Date.current.beginning_of_month.beginning_of_day..Date.current.end_of_month.end_of_day)
                .to_a.sum { |entry| entry.hours.to_f }
  end

  def my_expected_hours_month
    days = (Date.current.beginning_of_month..Date.current.end_of_month).count { |day| WkLeaveRule.working_date?(User.current.id, day) }
    (days * WkPlannerCapacity.hours_per_day(User.current.id, Date.current)).round(1)
  end

  def my_open_punch
    WkAttendance.where(:user_id => User.current.id, :end_time => nil).order(:start_time => :desc).first
  end

  def my_unread_announcements
    acknowledged = WkAnnouncementAcknowledgement.where(:user_id => User.current.id).pluck(:announcement_id)
    WkAnnouncement.where(:requires_acknowledgement => true).where.not(:id => acknowledged)
  end

  def my_leave_history(limit = 5)
    WkLeaveReq.where(:user_id => User.current.id).order(:start_date => :desc).limit(limit).to_a.map do |l|
      { :id => l.id, :from => l.start_date.to_date, :to => l.end_date.to_date,
        :type => Issue.where(:id => l.leave_type_id).pluck(:subject).first.to_s,
        :days => l.start_date.present? && l.end_date.present? ? (l.end_date.to_date - l.start_date.to_date).to_i + 1 : 0,
        :status => l.status.to_s }
    end
  end

  # The scraped payslip rows: period, reference, download link.
  def my_payslip_rows(limit = 5)
    WkPayslip.where(:user_id => User.current.id).order(:issued_on => :desc, :id => :desc).limit(limit).to_a.map do |p|
      { :period => p.period_name.to_s, :reference => p.reference.to_s, :id => p.id }
    end
  end

  def my_payslips
    WkPayslip.where(:user_id => User.current.id)
  end

  def my_expense_reports
    WkExpenseReport.where(:user_id => User.current.id)
  end

  def my_review
    WkPerformanceReview.where(:employee_id => User.current.id).order(:due_on => :desc, :id => :desc).first
  end

  def my_goals
    WkPerformanceGoal.where(:employee_id => User.current.id)
  end

  def my_documents
    WkHrDocument.where(:user_id => User.current.id, :visible_to_employee => true)
  end

  def my_training_due
    WkTrainingAssignment.where(:user_id => User.current.id, :status => %w[assigned in_progress])
  end

  def expiring_document_rows(limit = nil)
    rows = WkHrDocument.where(:expires_on => Date.current..(Date.current + 30)).includes(:user).order(:expires_on).to_a
    rows = rows.first(limit) if limit
    rows.map { |d| { :employee => d.user&.name.to_s, :title => d.title.to_s, :expires_on => d.expires_on } }
  end

  def open_requisition_rows(limit = nil)
    rows = WkRecruitmentRequisition.where(:status => %w[open on_hold]).order(:target_start, :id).to_a
    rows = rows.first(limit) if limit
    rows.map { |r| { :id => r.id, :title => r.title.to_s, :reference => r.reference.to_s, :target_start => r.target_start } }
  end

  def recent_announcements(limit = 5)
    WkAnnouncement.order(:id => :desc).limit(limit).to_a
  end

  # ---- Performance ----

  def performance_active_cycles
    @performance_active_cycles ||= WkPerformanceCycle.where(:status => 'active').order(:starts_on, :id).to_a
  end

  def performance_cycle_ids
    performance_active_cycles.map(&:id)
  end

  def performance_reviews
    @performance_reviews ||= WkPerformanceReview.where(:cycle_id => performance_cycle_ids).to_a
  end

  def performance_pending_reviews
    performance_reviews.reject { |r| r.status == 'acknowledged' }
  end

  def performance_pending_by_kind
    performance_pending_reviews.group_by(&:kind).map { |kind, list| [kind, list.size] }.sort_by { |_, count| -count }
  end

  # Weighted achievement of the goals that carry a weight, a target and an
  # actual value; nil when no goal is measurable yet.
  def performance_kpi_achievement
    goals = WkPerformanceGoal.where(:cycle_id => performance_cycle_ids).to_a
    measured = goals.select do |g|
      g.weightage.to_f > 0 && g.target_value.to_f > 0 && !g.actual_value.nil?
    end
    return nil if measured.empty?
    weight = measured.sum { |g| g.weightage.to_f }
    achieved = measured.sum { |g| g.weightage.to_f * (g.actual_value.to_f / g.target_value.to_f) }
    weight.zero? ? nil : (achieved / weight * 100.0).round(1)
  end

  # Done / total reviews per active cycle, optionally for one review kind.
  def performance_cycle_progress(kind = nil)
    reviews = kind.present? ? performance_reviews.select { |r| r.kind == kind.to_s } : performance_reviews
    performance_active_cycles.map do |cycle|
      list = reviews.select { |r| r.cycle_id == cycle.id }
      done = list.count { |r| r.status == 'acknowledged' }
      { :cycle => cycle.name, :done => done, :total => list.size,
        :percent => list.empty? ? 0.0 : (done.to_f / list.size * 100.0).round(1) }
    end
  end

  GOAL_STATUS_LABELS = { 'active' => :label_wk_goal_status_active, 'achieved' => :label_wk_goal_status_achieved,
                         'missed' => :label_wk_goal_status_missed, 'cancelled' => :label_wk_goal_status_cancelled }.freeze

  def performance_goal_status_counts
    WkPerformanceGoal.where(:cycle_id => performance_cycle_ids).group(:status).count
      .map { |status, count| [I18n.t(GOAL_STATUS_LABELS[status.to_s] || :label_wk_goal_status_active), count] }
      .sort_by { |_, count| -count }
  end

  # Team appraisals in progress per stage (the scraped 'Self review' row).
  def team_review_stage_counts
    reviews = team_open_reviews.to_a
    counts = Hash.new(0)
    reviews.each { |r| counts[I18n.t(REVIEW_KIND_LABELS[r.kind.to_s] || :label_wk_review_kind_self)] += 1 }
    counts.map { |label, count| [label, count] }.sort_by { |_, count| -count }
  end

  REVIEW_KIND_LABELS = { 'self' => :label_wk_review_kind_self, 'manager' => :label_wk_review_kind_manager,
                         'peer' => :label_wk_review_kind_peer }.freeze

  # The team's clock-in state today.
  def team_clockin_counts
    ids = team_user_ids
    return [] if ids.empty?
    checked = WkAttendance.where(:user_id => ids,
                                 :start_time => Date.current.beginning_of_day..Date.current.end_of_day)
                          .distinct.count(:user_id)
    [[I18n.t(:label_wk_checked_in), checked], [I18n.t(:label_wk_dash_not_checked_in), ids.size - checked]]
  end

  def performance_rating_distribution
    ratings = performance_reviews.map { |r| r.rating }.compact.map(&:to_f)
    ratings.group_by { |r| r.round }.sort.map { |band, list| [band.to_s, list.size] }
  end

  # Average final rating per department of the reviewed employees.
  def performance_department_ratings
    graded = performance_reviews.select { |r| !r.rating.nil? }
    return [] if graded.empty?
    departments = WkUser.where(:user_id => graded.map(&:employee_id).uniq).pluck(:user_id, :department_id).to_h
    names = WkCrmEnumeration.where(:id => departments.values.compact.uniq).pluck(:id, :name).to_h
    graded.group_by { |r| names[departments[r.employee_id]] || 'Unassigned' }.map do |name, list|
      [name, (list.sum { |r| r.rating.to_f } / list.size).round(2)]
    end.sort_by { |_, avg| -avg }
  end

  def performance_overdue_review_rows(limit = nil)
    rows = performance_reviews.select do |r|
      r.status != 'acknowledged' && r.due_on.present? && r.due_on.to_date < Date.current
    end.map do |r|
      { :id => r.id, :employee => r.employee&.name.to_s, :cycle => r.cycle&.name.to_s, :kind => r.kind.to_s,
        :days => (Date.current - r.due_on.to_date).to_i }
    end.sort_by { |row| -row[:days] }
    limit ? rows.first(limit) : rows
  end

  PLAN_STATUS_LABELS = { 'active' => :label_wk_plan_status_active, 'completed' => :label_wk_plan_status_completed,
                         'cancelled' => :label_wk_plan_status_cancelled }.freeze

  def performance_active_plans(limit = nil)
    plans = WkPerformancePlan.where(:status => 'active').includes(:employee).order(:period_end, :id).to_a
    plans = plans.first(limit) if limit
    plans.map do |plan|
      { :employee => plan.employee&.name.to_s, :title => plan.title.to_s,
        :ends_on => plan.period_end, :status => I18n.t(PLAN_STATUS_LABELS[plan.status.to_s] || :label_wk_plan_status_active),
        :progress => plan.objectives_total.to_i.zero? ? 0 : (plan.objectives_met.to_f / plan.objectives_total * 100.0).round(1) }
    end
  end

  def performance_pending_recommendations
    WkPerformanceRecommendation.where(:status => 'submitted').where.not(:outcome => 'none')
                              .includes(:employee).order(:id).to_a
  end

  # ---- Recruitment ----

  def recruitment_open_requisitions
    WkRecruitmentRequisition.where(:status => %w[open on_hold]).to_a
  end

  def recruitment_open_headcount
    recruitment_open_requisitions.sum { |r| r.headcount.to_i }
  end

  def recruitment_applications
    @recruitment_applications ||= WkRecruitmentApplication.includes(:candidate, :requisition, :stage).to_a
  end

  def recruitment_active_applications
    recruitment_applications.select { |a| a.status == 'active' }
  end

  def recruitment_offers_released
    recruitment_active_applications.count { |a| a.stage.present? && a.stage.stage_kind == 'offer' }
  end

  def recruitment_offers_accepted
    recruitment_applications.count { |a| a.status == 'hired' }
  end

  # Applications per stage in pipeline order, with the pass rate from the
  # previous stage.
  def recruitment_pipeline
    stages = WkRecruitmentStage.where(:status => 'active').order(:sort_order, :id).to_a
    previous = nil
    stages.map do |stage|
      count = recruitment_active_applications.count { |a| a.stage_id == stage.id }
      percent = previous.nil? || previous.zero? ? nil : (count.to_f / previous * 100.0).round(1)
      previous = count
      { :name => stage.name, :count => count, :percent => percent }
    end
  end

  # Average days between applying and being hired; nil when nobody was hired.
  def recruitment_time_to_hire
    hired = recruitment_applications.select { |a| a.status == 'hired' && a.applied_on.present? }
    return nil if hired.empty?
    total = hired.sum { |a| (a.updated_at.to_date - a.applied_on.to_date).to_i }
    (total.to_f / hired.size).round(1)
  end

  # Upcoming interviews: the interviews booked in wk_recruitment_interviews that
  # are still ahead of us and still scheduled, soonest first.
  def recruitment_interview_rows(limit = nil)
    rows = WkRecruitmentInterview.upcoming.includes(:application => [:candidate, :requisition]).to_a
    rows = rows.first(limit) if limit
    rows.map do |interview|
      { :candidate => interview.candidate_name, :requisition => interview.requisition_title,
        :when => interview.scheduled_at, :mode => interview.mode.to_s,
        :interviewer => interview.interviewer.to_s, :id => interview.id }
    end
  end

  def upcoming_interview_count
    WkRecruitmentInterview.upcoming.count
  end

  # Applications that sat in the same stage for more than two weeks.
  def recruitment_stale_rows(days = 14, limit = nil)
    cutoff = Date.current - days
    rows = recruitment_active_applications.select { |a| a.updated_at.to_date <= cutoff }
    rows = rows.sort_by { |a| a.updated_at }.first(limit) if limit
    rows.map do |a|
      { :candidate => "#{a.candidate&.first_name} #{a.candidate&.last_name}".strip,
        :requisition => a.requisition&.title.to_s, :stage => a.stage&.name.to_s,
        :days => (Date.current - a.updated_at.to_date).to_i }
    end
  end

  def recruitment_hiring_trend
    months = month_starts
    months.map do |month|
      applied = recruitment_applications.count { |a| a.created_at.to_date >= month && a.created_at.to_date <= month.end_of_month }
      hired = recruitment_applications.count { |a| a.status == 'hired' && a.updated_at.to_date >= month && a.updated_at.to_date <= month.end_of_month }
      [month, applied, hired]
    end
  end

  RECRUITMENT_SOURCE_LABELS = { 'referral' => :label_wk_source_referral, 'website' => :label_wk_source_job_board,
                                'agency' => :label_wk_source_agency, 'internal' => :label_wk_source_internal,
                                'other' => :label_wk_source_other }.freeze

  def recruitment_source_counts
    recruitment_applications.group_by { |a| a.candidate&.source.to_s.presence || 'unknown' }
                            .map do |source, list|
      [I18n.t(RECRUITMENT_SOURCE_LABELS[source] || :label_wk_source_unknown), list.size]
    end.sort_by { |_, count| -count }
  end

  def recruitment_rejected_count
    recruitment_applications.count { |a| a.status == 'rejected' }
  end

  # ---- Project & Workforce ----

  # The cards read the planner's capacity maths ("this week" and "the next four
  # weeks") for the employees the department/location filters select.
  def workforce_user_ids
    employee_scope.distinct.pluck(:user_id)
  end

  def workforce_week
    today = Date.current
    today.beginning_of_week..today.end_of_week
  end

  def workforce_summary(from_date, to_date)
    WkPlannerCapacity.summary(from_date, to_date, :user_ids => workforce_user_ids)
  end

  def workforce_utilization_percent
    workforce_summary(workforce_week.first, workforce_week.last)[:utilization]
  end

  def workforce_overallocated_count
    workforce_summary(workforce_week.first, workforce_week.last)[:rows].count { |row| row[:utilization] > 100.0 }
  end

  # Allocated, over capacity, free and on-leave hours per employee for the
  # current week, busiest first.
  def workforce_team_load
    from_date = workforce_week.first
    to_date = workforce_week.last
    summary = workforce_summary(from_date, to_date)
    leave_hours = Hash.new(0.0)
    leave_entries = WkPlannerCapacity.leave_entries(from_date, to_date, workforce_user_ids)
    (from_date..to_date).each do |date|
      leave_entries.each { |entry| leave_hours[entry.user_id] += WkPlannerCapacity.hours_on(entry, date) }
    end
    names = workforce_user_names(summary[:rows].map { |row| row[:user_id] })
    summary[:rows].map do |row|
      { :user_id => row[:user_id], :name => names[row[:user_id]].to_s,
        :allocated => row[:planned].to_f.round(2), :over => row[:overtime].to_f.round(2),
        :free => row[:idle].to_f.round(2), :on_leave => leave_hours[row[:user_id]].to_f.round(2),
        :utilization => row[:utilization] }
    end.sort_by { |row| [-row[:utilization], row[:name]] }
  end

  # Open leave conflicts recorded by the workforce conflict scan.
  def workforce_leave_conflicts(limit = 10)
    WkWorkforceConflict.open.where(:kind => 'leave_conflict').includes(:employee, :project)
                         .order(:id).limit(limit).to_a
  end

  # Employees over capacity in the next four weeks, worst first.
  def workforce_overallocated(weeks = 4, limit = 10)
    to_date = Date.current + weeks * 7 - 1
    rows = workforce_summary(Date.current, to_date)[:rows].select { |row| row[:utilization] > 100.0 }
    names = workforce_user_names(rows.map { |row| row[:user_id] })
    rows.sort_by { |row| -row[:utilization] }.first(limit).map do |row|
      { :user_id => row[:user_id], :name => names[row[:user_id]].to_s,
        :utilization => row[:utilization], :planned => row[:planned].to_f.round(2),
        :available => row[:available].to_f.round(2), :over => row[:overtime].to_f.round(2) }
    end
  end

  def workforce_user_names(user_ids)
    User.where(:id => user_ids).pluck(:id, :firstname, :lastname).each_with_object({}) do |(id, first, last), out|
      out[id] = "#{first} #{last}".strip
    end
  end

  private

  def month_starts
    months = []
    cursor = from.beginning_of_month
    while cursor <= to
      months << cursor
      cursor = cursor.next_month
    end
    months
  end
end
