class WkHrReport
  Report = Struct.new(:slug, :title, :category, :filters, :columns, :builder, :key_column_index, :note, :dims,
                      :footer_label, :footer, keyword_init: true)

  CATEGORIES = ['Workforce', 'Leave and holidays', 'Attendance', 'Payroll', 'Expenses',
                'Training and onboarding', 'Recruitment', 'Performance', 'Compensation',
                'Documents and announcements', 'Workforce planning', 'Data quality'].freeze

  # Workforce settings stored in WkSetting under wktime_workforce_settings.
  def self.wf_setting(key, default)
    WkSetting.workforce(key, default)
  end

  def self.build(ctx)
    { :as_of => ctx[:as_of], :from => ctx[:from], :to => ctx[:to],
      :department_id => ctx[:department_id], :location_id => ctx[:location_id] }
  end

  def self.all
    @all ||= definitions
  end

  def self.find(slug)
    all.detect { |r| r.slug == slug.to_s }
  end

  def self.grouped
    CATEGORIES.map { |c| [c, all.select { |r| r.category == c }] }.reject { |_, list| list.empty? }
  end

  def self.rows(report, ctx)
    report.builder.call(ctx) || []
  end

  # Footer of a report table: numeric columns are summed (a percentage column
  # is summed too and shown with one decimal, "100.0 %"), the rest carry an em
  # dash, the first column holds the footer label (Total by default).
  def self.totals(rows, column_count, footer_label = nil)
    totals = Array.new(column_count)
    return totals if column_count.zero?
    totals[0] = footer_label.presence || I18n.t(:label_wk_total)
    (1...column_count).each do |index|
      values = rows.map { |row| row.to_a[index] }.compact
      numbers = values.map { |v| v.to_s.sub('%', '').strip }
      percent = values.any? { |v| v.to_s.include?('%') }
      if values.present? && numbers.all? { |v| numeric_value(v) }
        sum = numbers.map { |v| numeric_value(v) }.sum
        totals[index] = percent ? format('%.1f %%', sum) : (sum == sum.round ? sum.to_i : sum.round(2))
      else
        totals[index] = DASH
      end
    end
    totals
  end

  DASH = "\u2014".freeze

  def self.numeric_value(value)
    Float(value, exception: false)
  end

  # ---------- shared helpers ----------
  def self.employee_scope(ctx)
    scope = User.active
    if ctx[:department_id].present?
      scope = scope.where(:id => WkUser.where(:department_id => ctx[:department_id].to_i).pluck(:user_id))
    end
    if ctx[:location_id].present?
      scope = scope.where(:id => WkUser.where(:location_id => ctx[:location_id].to_i).pluck(:user_id))
    end
    scope
  end

  def self.employees(ctx)
    employee_scope(ctx).order(:firstname, :lastname).to_a
  end

  def self.wk_users_index
    @wk_users_index ||= WkUser.all.index_by(&:user_id)
  end

  def self.reset_cache!
    @wk_users_index = nil
    @user_names = nil
    @dept_names = nil
    @loc_names = nil
  end

  def self.dept_label(dept_id)
    return '(none)' if dept_id.blank?
    @dept_names ||= WkCrmEnumeration.where(:enum_type => 'DP').pluck(:id, :name).to_h
    @dept_names[dept_id.to_i].to_s
  end

  def self.holiday_calendar_for(location_id)
    WkHolidayCalendar.where(:active => true).order(:name).to_a.detect do |cal|
      ids = cal.location_ids.to_s.split(',').map(&:to_i).reject(&:zero?)
      ids.include?(location_id.to_i)
    end
  end

  def self.holiday_calendar_name(location_id)
    cal = holiday_calendar_for(location_id)
    cal.present? ? cal.name.to_s : ''
  end

  def self.holiday_country(location_id)
    return '' if location_id.blank?
    loc = WkLocation.where(:id => location_id).first
    return '' if loc.nil? || loc.address_id.blank?
    addr = WkAddress.where(:id => loc.address_id).first
    addr.present? ? addr.country.to_s : ''
  end

  def self.loc_name_by_id(location_id)
    @loc_names ||= WkLocation.pluck(:id, :name).to_h
    @loc_names[location_id.to_i].to_s
  end

  def self.user_name(id)
    @user_names ||= User.pluck(:id, :firstname, :lastname).map { |i, f, l| [i, "#{f} #{l}"] }.to_h
    @user_names[id].to_s
  end

  def self.dept_name(user)
    wk = wk_users_index[user.id]
    wk.present? && wk.department.present? ? wk.department.name : ''
  end

  # Department chain of an employee, root first: "Northwind Labs › Engineering › Platform".
  def self.dept_path(user)
    wk = wk_users_index[user.id]
    dept = wk.present? ? wk.department : nil
    names = []
    seen = {}
    while dept.present? && !seen[dept.id]
      seen[dept.id] = true
      names.unshift(dept.name.to_s)
      dept = dept.department_id.present? ? WkCrmEnumeration.find_by(:id => dept.department_id) : nil
    end
    names.join(" \u203a ")
  end

  def self.loc_name(user)
    wk = wk_users_index[user.id]
    wk.present? && wk.location.present? ? wk.location.name : ''
  end

  def self.emp_number(user)
    wk = wk_users_index[user.id]
    wk.present? ? wk.employee_id.to_s : ''
  end

  def self.hours_in(ctx, user_id)
    TimeEntry.where(:user_id => user_id).where(:spent_on => ctx[:from]..ctx[:to]).sum(:hours).to_f
  end

  def self.leave_days_in(ctx, user_id)
    requests = WkLeaveReq.get_all.where(:user_id => user_id, :wk_statuses => { :status => 'A' }).to_a.select do |r|
      r.start_date.to_date <= ctx[:to] && r.end_date.to_date >= ctx[:from]
    end
    requests.sum { |r| WkLeaveRule.request_days(r).to_f }
  end

  def self.allocations_in(ctx, user_id)
    WkWorkforceAllocation.where(:employee_id => user_id).to_a.select do |a|
      a.start_on <= ctx[:to] && (a.end_on.nil? || a.end_on >= ctx[:from])
    end
  end

  def self.allocated_percent(ctx, user_id)
    allocations_in(ctx, user_id).sum { |a| a.allocation_percent.to_f }
  end

  def self.working_days_between(from, to)
    (from..to).count { |d| ![0, 6].include?(d.wday) }
  end

  # ---------- report definitions ----------
  def self.definitions
    [
      Report.new(slug: 'headcount_by_department', title: 'Headcount by department', category: 'Workforce',
                 filters: :as_of, dims: [:department, :location], columns: ['Department', 'Headcount', 'Share'],
                 builder: ->(c) {
                   emps = employees(c)
                   total = emps.size
                   counts = Hash.new(0)
                   emps.each { |u| counts[dept_name(u)] += 1 }
                   counts.map { |d, n| [d.to_s.empty? ? '(none)' : d, n, "#{total.zero? ? 0 : (n * 100.0 / total).round(1)} %"] }
                 }),
      Report.new(slug: 'headcount_by_location', title: 'Headcount by location', category: 'Workforce',
                 filters: :as_of, dims: [:department, :location], columns: ['Location', 'Headcount', 'Share'],
                 builder: ->(c) {
                   emps = employees(c)
                   total = emps.size
                   counts = Hash.new(0)
                   emps.each { |u| counts[loc_name(u)] += 1 }
                   counts.map { |d, n| [d.to_s.empty? ? '(none)' : d, n, "#{total.zero? ? 0 : (n * 100.0 / total).round(1)} %"] }
                 }),
            Report.new(slug: 'headcount_by_status', title: 'Headcount by status', category: 'Workforce',
                 filters: :as_of, dims: [:department, :location], columns: ['Status', 'Headcount', 'Share'],
                 builder: ->(c) {
                   emps = employee_scope(c).to_a
                   total = emps.size
                   by = emps.group_by(&:status)
                   { 1 => 'active', 2 => 'registered', 3 => 'locked' }.map do |k, lbl|
                     n = by[k].to_a.size
                     [lbl, n, "#{total.zero? ? 0.0 : (n * 100.0 / total).round(1)} %"]
                   end
                 }),
      Report.new(slug: 'hires_and_exits', title: 'New hires and exits', category: 'Workforce',
                 filters: :period, dims: [:department, :location], columns: ['Employee', 'Type', 'Date', 'Department'],
                 builder: ->(c) {
                   rows = []
                   employees(c).each do |u|
                     wk = wk_users_index[u.id]
                     next if wk.nil?
                     join = wk.join_date
                     term = wk.termination_date
                     if join.present? && join.to_date >= c[:from] && join.to_date <= c[:to]
                       rows << [u.name, 'Hired', join.to_date.to_s, dept_name(u)]
                     end
                     if term.present? && term.to_date >= c[:from] && term.to_date <= c[:to]
                       rows << [u.name, 'Exit', term.to_date.to_s, dept_name(u)]
                     end
                   end
                   rows
                 }),
            Report.new(slug: 'employment_changes', title: 'Employment changes', category: 'Workforce',
                 filters: :period, dims: [:department, :location], columns: ['Reason', 'Count'],
                 builder: ->(c) {
                   WkEmploymentChange.between(c[:from], c[:to]).to_a.group_by { |ch| ch.reason.to_s }.map do |reason, list|
                     [reason.empty? ? '(none)' : reason, list.size]
                   end
                 }),
      Report.new(slug: 'milestones', title: 'Upcoming milestones', category: 'Workforce',
                 filters: :period, dims: [:department, :location], columns: ['Employee', 'Milestone', 'Date', 'Years'],
                 builder: ->(c) {
                   rows = []
                   employees(c).each do |u|
                     wk = wk_users_index[u.id]
                     next if wk.nil?
                     if wk.join_date.present?
                       d = wk.join_date.to_date
                       (c[:from].year..c[:to].year).each do |y|
                         anniversary = Date.new(y, d.month, d.day) rescue next
                         next if anniversary < c[:from] || anniversary > c[:to]
                         rows << [u.name, 'Work anniversary', anniversary.to_s, (y - d.year).to_s]
                       end
                     end
                     if wk.birth_date.present?
                       d = wk.birth_date.to_date
                       (c[:from].year..c[:to].year).each do |y|
                         birthday = Date.new(y, d.month, d.day) rescue next
                         next if birthday < c[:from] || birthday > c[:to]
                         rows << [u.name, 'Birthday', birthday.to_s, (y - d.year).to_s]
                       end
                     end
                   end
                   rows.sort_by { |r| r[2] }
                 }),

      Report.new(slug: 'leave_balances', title: 'Leave balances', category: 'Leave and holidays',
                 filters: :as_of, dims: [:department, :location], columns: ['Employee', 'Employee number', 'Department', 'Leave type', 'Leave year',
                                            'Entitled', 'Used', 'Adjusted', 'Carried over or expired', 'Balance',
                                            'Pending', 'Available'],
                 builder: ->(c) {
                   rows = []
                   employees(c).each do |u|
                     balances = WkUserLeave.where(:user_id => u.id).to_a
                     next if balances.empty?
                     grouped = balances.group_by(&:issue_id)
                     grouped.each do |issue_id, list|
                       latest = list.max_by { |l| l.accrual_on || Date.new(1970, 1, 1) }
                       year = latest.accrual_on.present? ? latest.accrual_on.to_date.year : c[:as_of].year
                       entry_entitled = WkLeaveLedgerEntry.where(:user_id => u.id, :leave_type_id => issue_id, :entry_type => 'entitlement').sum(:days).to_f
                       entry_adjusted = WkLeaveLedgerEntry.where(:user_id => u.id, :leave_type_id => issue_id, :entry_type => %w[adjustment opening]).sum(:days).to_f
                       entry_carried = WkLeaveLedgerEntry.where(:user_id => u.id, :leave_type_id => issue_id, :entry_type => 'carry_over').sum(:days).to_f
                       used = latest.used.to_f
                       balance = latest.balance.to_f + latest.accrual.to_f - used
                       pending = WkLeaveReq.get_all.where(:user_id => u.id, :leave_type_id => issue_id, :wk_statuses => { :status => 'S' }).to_a
                                           .sum { |r| WkLeaveRule.request_days(r).to_f }
                       rows << [u.name, emp_number(u), dept_name(u), Issue.where(:id => issue_id).pluck(:subject).first.to_s,
                                year, entry_entitled.round(2), used.round(2), entry_adjusted.round(2),
                                entry_carried.round(2), balance.round(2), pending.round(2), (balance - pending).round(2)]
                     end
                   end
                   rows
                 }),
            Report.new(slug: 'leave_utilization', title: 'Leave taken', category: 'Leave and holidays',
                 filters: :period, dims: [:department, :location], columns: ['Leave type', 'Requests', 'Employees', 'Days taken', 'Average days'],
                 builder: ->(c) {
                   rows = []
                   emps = employees(c)
                   reqs = WkLeaveReq.get_all.where(:wk_statuses => { :status => 'A' }, :user_id => emps.map(&:id)).to_a.select do |r|
                     r.start_date.to_date <= c[:to] && r.end_date.to_date >= c[:from]
                   end
                   reqs.group_by(&:leave_type_id).each do |type_id, list|
                     days = list.sum { |r| WkLeaveRule.request_days(r).to_f }
                     emp_count = list.map(&:user_id).uniq.size
                     rows << [Issue.where(:id => type_id).pluck(:subject).first.to_s, list.size, emp_count,
                              days.round(2), emp_count.zero? ? 0.0 : (days / emp_count).round(2)]
                   end
                   rows
                 }),
            Report.new(slug: 'leave_approvals', title: 'Approval workload', category: 'Leave and holidays',
                 filters: nil, dims: [:department, :location], columns: ['Approver', 'Waiting', 'Overdue', 'Oldest (days)'],
                 builder: ->(c) {
                   rows = []
                   WkLeaveApproval.includes(:decisions).to_a.group_by(&:approver_user_id).each do |approver_id, list|
                     waiting = list.select { |a| %w[waiting pending].include?(a.state) }
                     oldest = waiting.map { |a| a.created_at }.compact.min
                     overdue = waiting.count { |a| a.created_at.present? && a.created_at.to_date < c[:as_of] - 3 }
                     name = approver_id.present? ? user_name(approver_id) : '(unassigned)'
                     rows << [name, waiting.size, overdue, oldest.present? ? (c[:as_of] - oldest.to_date).to_i : 0]
                   end
                   rows
                 }),
            Report.new(slug: 'attendance_summary', title: 'Attendance summary', category: 'Attendance',
                 filters: :period, dims: [:department, :location],
                 columns: ['Employee', 'Employee number', 'Department', 'Expected', 'Worked', 'Overtime', 'Leave', 'Holidays',
                           'Days missing', 'Days to review'],
                 builder: ->(c) {
                   expected_days = working_days_between(c[:from], c[:to])
                   holiday_dates = WkPublicHoliday.where(:holiday_date => c[:from]..c[:to]).pluck(:holiday_date).map(&:to_date)
                   rows = []
                   employees(c).each do |u|
                     entries = TimeEntry.where(:user_id => u.id).where(:spent_on => c[:from]..c[:to]).to_a
                     worked_hours = entries.sum { |e| e.hours.to_f }
                     worked_days = worked_hours / 8.0
                     leave_days = leave_days_in(c, u.id)
                     holiday_count = holiday_dates.count { |d| ![0, 6].include?(d.wday) }
                     missing = [expected_days - holiday_count - leave_days - worked_days, 0].max.round(1)
                     overtime = [worked_hours - expected_days * 8.0, 0].max.round(1)
                     review = (c[:from]..c[:to]).count do |d|
                       next false if [0, 6].include?(d.wday)
                       worked = WkAttendance.where(:user_id => u.id, :start_time => d.beginning_of_day..d.end_of_day).sum(:hours).to_f
                       capacity = WkPlannerCapacity.day_capacity(u.id, d).to_f
                       worked > 0 && capacity > 0 && worked < capacity
                     end
                     rows << [u.name, emp_number(u), dept_name(u), expected_days, worked_days.round(1), overtime,
                              leave_days.round(1), holiday_count, missing, review]
                   end
                   rows
                 }),
            Report.new(slug: 'attendance_exceptions', title: 'Attendance exceptions', category: 'Attendance',
                 filters: :period, dims: [:department, :location], columns: ['Date', 'Employee', 'Department', 'Status', 'Expected', 'Worked'],
                 builder: ->(c) {
                   rows = []
                   entries = WkAttendance.where('start_time >= ? AND start_time <= ?', c[:from].beginning_of_day, c[:to].end_of_day).to_a
                   grouped = entries.group_by { |e| [e.user_id, e.start_time.to_date] }
                   employees(c).each do |u|
                     (c[:from]..c[:to]).each do |date|
                       next if [0, 6].include?(date.wday)
                       expected = WkPlannerCapacity.day_capacity(u.id, date).to_f
                       next if expected <= 0
                       list = grouped[[u.id, date]] || []
                       worked = list.sum { |e| e.hours.to_f }.round(2)
                       next if worked >= expected
                       status = if list.empty?
                                  'Missing'
                                elsif list.any? { |e| e.end_time.nil? }
                                  'Open'
                                else
                                  'Short'
                                end
                       rows << [date.strftime('%m/%d/%Y'), u.name, dept_name(u), status, expected.round(1), worked]
                     end
                   end
                   rows
                 }),
            Report.new(slug: 'attendance_overtime', title: 'Overtime by department', category: 'Attendance',
                 filters: :period, dims: [:department, :location], columns: ['Department', 'Employees', 'Worked', 'Overtime'],
                 builder: ->(c) {
                   expected = working_days_between(c[:from], c[:to]) * 8.0
                   grouped = Hash.new { |h, k| h[k] = { :employees => 0, :worked => 0.0, :overtime => 0.0 } }
                   employees(c).each do |u|
                     worked = TimeEntry.where(:user_id => u.id, :spent_on => c[:from]..c[:to]).sum(:hours).to_f
                     key = dept_name(u)
                     grouped[key][:employees] += 1
                     grouped[key][:worked] += worked
                     grouped[key][:overtime] += [worked - expected, 0].max
                   end
                   grouped.map { |d, v| [d.to_s.empty? ? '(none)' : d, v[:employees], v[:worked].round(1), v[:overtime].round(1)] }
                 }),

      Report.new(slug: 'documents_expiring', title: 'Documents expiring', category: 'Documents and announcements',
                 filters: :period, dims: [:department, :location], columns: ['Employee', 'Category', 'Title', 'Expires on', 'Status'],
                 builder: ->(c) {
                   WkHrDocument.includes(:user, :category).where(:expires_on => c[:from]..c[:to]).order(:expires_on).to_a.map do |doc|
                     [doc.user&.name.to_s, doc.category&.name.to_s, doc.title, doc.expires_on.to_s, doc.status_label]
                   end
                 }),
            Report.new(slug: 'acknowledgement_status', title: 'Acknowledgement status', category: 'Documents and announcements',
                 filters: nil, dims: [:department, :location],
                 columns: ['Announcement', 'Version', 'Publish at', 'Audience', 'Acknowledged', 'Pending', 'Acknowledged (%)'],
                 builder: ->(_c) {
                   WkAnnouncement.order(:id => :desc).limit(100).to_a.map do |a|
                     target_ids = a.audience_user_ids
                     acked = WkAnnouncementAcknowledgement.where(:announcement_id => a.id).pluck(:user_id) & target_ids
                     pct = target_ids.empty? ? 0.0 : (acked.size * 100.0 / target_ids.size).round(1)
                     [a.title, a.version, a.publish_at.present? ? a.publish_at.strftime('%m/%d/%Y') : '',
                      target_ids.size, acked.size, (target_ids - acked).size, "#{pct} %"]
                   end
                 }),

      Report.new(slug: 'onboarding_completion', title: 'Onboarding and offboarding completion', category: 'Training and onboarding',
                 filters: :period, dims: [:department, :location], columns: ['Employee', 'Total tasks', 'Completed', 'Progress %'],
                 builder: ->(c) {
                   employees(c).map do |u|
                     tasks = WkOnboardingTask.where(:user_id => u.id).to_a
                     next nil if tasks.empty?
                     done = tasks.count { |t| t.status == 'completed' }
                     [u.name, tasks.size, done, (done * 100 / tasks.size)]
                   end.compact
                 }),
            Report.new(slug: 'onboarding_overdue_tasks', title: 'Overdue checklist tasks', category: 'Training and onboarding',
                 filters: :as_of, dims: [:department, :location], columns: ['Employee', 'Checklist', 'Task', 'Owner', 'Due', 'Days overdue'],
                 builder: ->(c) {
                   WkOnboardingTask.where.not(:status => 'completed').where('due_date IS NOT NULL AND due_date < ?', c[:as_of])
                                   .order(:due_date).to_a.map do |t|
                     user = User.where(:id => t.user_id).first
                     owner = user.present? && user.parent_id.present? ? user_name(user.parent_id) : ''
                     [user_name(t.user_id), t.category.to_s, t.name, owner,
                      t.due_date.strftime('%m/%d/%Y'), (c[:as_of] - t.due_date).to_i]
                   end
                 }),
      Report.new(slug: 'training_compliance', title: 'Training compliance by department', category: 'Training and onboarding',
                 filters: :as_of, dims: [:department, :location], columns: ['Department', 'Employees', 'Required assignments', 'Completed', 'Compliance %'],
                 note: 'A course counts as required when it is marked mandatory or when a mandatory-training rule applies to the employee.',
                 builder: ->(c) {
                   mandatory_ids = WkTraining.where(:is_mandatory => true).pluck(:id)
                   grouped = Hash.new { |h, k| h[k] = { :employees => 0, :assigned => 0, :completed => 0 } }
                   employees(c).each do |u|
                     required = (mandatory_ids + WkTrainingRequirementRule.training_ids_for(u)).uniq
                     assigned = WkTrainingAssignment.where(:user_id => u.id, :training_id => required).to_a
                     grouped[dept_name(u)][:employees] += 1
                     grouped[dept_name(u)][:assigned] += required.size
                     grouped[dept_name(u)][:completed] += assigned.count { |a| a.status == 'completed' }
                   end
                   grouped.map do |d, v|
                     pct = v[:assigned].zero? ? 0 : (v[:completed] * 100.0 / v[:assigned]).round(1)
                     [d.to_s.empty? ? '(none)' : d, v[:employees], v[:assigned], v[:completed], "#{pct} %"]
                   end
                 }),
      Report.new(slug: 'training_completions', title: 'Completed training', category: 'Training and onboarding',
                 filters: :period, dims: [:department, :location], columns: ['Employee', 'Course', 'Completed on', 'Expires on', 'Score'],
                 builder: ->(c) {
                   WkTrainingAssignment.includes(:training).where(:status => 'completed')
                                        .where(:completed_on => c[:from]..c[:to]).to_a.map do |a|
                     name = User.where(:id => a.user_id).pluck(:firstname, :lastname).map { |f, l| "#{f} #{l}" }.first.to_s
                     [name, a.training&.name.to_s, a.completed_on.to_s, a.expiry_date.to_s, a.score.to_s]
                   end
                 }),
      Report.new(slug: 'training_upcoming_sessions', title: 'Upcoming training sessions', category: 'Training and onboarding',
                 filters: :period, dims: [], columns: ['Course', 'Starts at', 'Ends at', 'Location', 'Capacity', 'Status'],
                 builder: ->(c) {
                   WkTrainingSession.includes(:training).where(:starts_at => c[:from].beginning_of_day..c[:to].end_of_day)
                                    .order(:starts_at).to_a.map do |s|
                     [s.training&.name.to_s, s.starts_at&.strftime('%d/%m/%Y %H:%M').to_s,
                      s.ends_at&.strftime('%d/%m/%Y %H:%M').to_s, s.location.to_s, s.capacity.to_s, s.status]
                   end
                 }),
      Report.new(slug: 'training_expiring', title: 'Expiring certifications', category: 'Training and onboarding',
                 filters: :period, dims: [:department, :location], columns: ['Employee', 'Course', 'Expires on', 'Due status'],
                 builder: ->(c) {
                   WkTrainingAssignment.includes(:training).where(:expiry_date => c[:from]..c[:to]).to_a.map do |a|
                     name = User.where(:id => a.user_id).pluck(:firstname, :lastname).map { |f, l| "#{f} #{l}" }.first.to_s
                     [name, a.training&.name.to_s, a.expiry_date.to_s, a.status]
                   end
                 }),

      Report.new(slug: 'recruitment_time_to_hire', title: 'Time to hire', category: 'Recruitment',
                 filters: :period, dims: [:department, :location], columns: ['Requisition', 'Title', 'Target start', 'Hired', 'Days to hire'],
                 builder: ->(c) {
                   WkRecruitmentRequisition.order(:id => :desc).to_a.map do |req|
                     hired = WkRecruitmentApplication.where(:requisition_id => req.id, :status => 'hired').to_a
                     next nil if hired.empty?
                     hired_on = hired.map { |a| a.updated_at&.to_date }.compact.max
                     days = req.created_at.present? && hired_on.present? ? (hired_on - req.created_at.to_date).to_i : nil
                     [req.reference.to_s, req.title, req.target_start.to_s, hired_on.to_s, days.to_s]
                   end.compact
                 }),
            Report.new(slug: 'recruitment_pipeline', title: 'Pipeline by stage', category: 'Recruitment',
                 filters: nil, dims: [:department, :location], columns: ['Stage', 'Applications', 'Share'],
                 builder: ->(_c) {
                   total = WkRecruitmentApplication.count
                   WkRecruitmentStage.order(:sort_order, :id).to_a.map do |stage|
                     apps = WkRecruitmentApplication.where(:stage_id => stage.id).count
                     [stage.name.to_s, apps, "#{total.zero? ? 0.0 : (apps * 100.0 / total).round(1)} %"]
                   end
                 }),
      Report.new(slug: 'recruitment_sources', title: 'Source effectiveness', category: 'Recruitment',
                 filters: :period, dims: [:department, :location], columns: ['Source', 'Candidates', 'Applications', 'Hires'],
                 builder: ->(_c) {
                   WkRecruitmentCandidate.group(:source).count.map do |source, count|
                     ids = WkRecruitmentCandidate.where(:source => source).pluck(:id)
                     apps = WkRecruitmentApplication.where(:candidate_id => ids)
                     [source.to_s.empty? ? '(none)' : source, count, apps.count, apps.where(:status => 'hired').count]
                   end
                 }),
            Report.new(slug: 'recruitment_hires_and_exits', title: 'Hiring and exits', category: 'Recruitment',
                 filters: :period, dims: [:department, :location],
                 columns: ['Department', 'Hires', 'Exits', 'Openings still to fill'],
                 builder: ->(c) {
                   groups = Hash.new { |h, k| h[k] = { :hires => 0, :exits => 0 } }
                   employees(c).each do |u|
                     wk = wk_users_index[u.id]
                     next if wk.nil?
                     d = dept_name(u)
                     if wk.join_date.present? && wk.join_date.to_date >= c[:from] && wk.join_date.to_date <= c[:to]
                       groups[d][:hires] += 1
                     end
                     if wk.termination_date.present? && wk.termination_date.to_date >= c[:from] && wk.termination_date.to_date <= c[:to]
                       groups[d][:exits] += 1
                     end
                   end
                   WkRecruitmentRequisition.where(:status => 'open').to_a.each do |req|
                     groups[dept_label(req.department_id)][:hires] += 0
                   end
                   open_by_dept = WkRecruitmentRequisition.where(:status => 'open').to_a.group_by { |r| dept_label(r.department_id) }
                   keys = (groups.keys + open_by_dept.keys).uniq
                   keys.map do |d|
                     v = groups[d] || { :hires => 0, :exits => 0 }
                     openings = (open_by_dept[d] || []).sum { |r| r.headcount.to_i }
                     [d.to_s.empty? ? '(none)' : d, v[:hires], v[:exits], openings]
                   end
                 }),
            Report.new(slug: 'performance_cycle_completion', title: 'Review cycle completion', category: 'Performance',
                 filters: :period, dims: [:department, :location],
                 columns: ['Cycle', 'Status', 'Reviews', 'Self-assessment', 'Manager assessment', 'Assessed', 'Shared', 'Complete'],
                 builder: ->(_c) {
                   WkPerformanceCycle.order(:id => :desc).to_a.map do |cyc|
                     reviews = WkPerformanceReview.where(:cycle_id => cyc.id).to_a
                     done = reviews.count { |r| %w[submitted acknowledged].include?(r.status) }
                     [cyc.name, cyc.status, reviews.size,
                      reviews.count { |r| r.kind == 'self' }, reviews.count { |r| r.kind == 'manager' },
                      reviews.count { |r| r.rating.present? }, reviews.count { |r| r.status == 'acknowledged' }, done]
                   end
                 }),
      Report.new(slug: 'performance_rating_distribution', title: 'Rating distribution', category: 'Performance',
                 filters: :period, dims: [:department, :location], columns: ['Rating', 'Reviews'],
                 builder: ->(_c) {
                   WkPerformanceReview.where.not(:rating => nil).group(:rating).count.map { |r, n| [r.to_s, n] }
                 }),
            Report.new(slug: 'performance_goal_status', title: 'Goal status', category: 'Performance',
                 filters: :period, dims: [:department, :location],
                 columns: ['Department', 'Goals', 'On track', 'At risk', 'Off track', 'Done', 'Cancelled', 'Average progress'],
                 builder: ->(_c) {
                   WkPerformanceGoal.all.to_a.group_by { |g| dept_label(g.department_id) }.map do |dept, list|
                     active = list.select { |g| g.status == 'active' }
                     avg = list.empty? ? 0.0 : (list.sum { |g| g.progress.to_f } / list.size).round(1)
                     [dept, list.size,
                      active.count { |g| g.progress.to_f >= 60 }, active.count { |g| g.progress.to_f >= 30 && g.progress.to_f < 60 },
                      active.count { |g| g.progress.to_f < 30 }, list.count { |g| g.status == 'achieved' },
                      list.count { |g| g.status == 'cancelled' }, avg]
                   end
                 }),
            Report.new(slug: 'performance_appraisal_history', title: 'Appraisal history', category: 'Performance',
                 filters: :period, dims: [:department, :location],
                 columns: ['Employee', 'Department', 'Cycle', 'Period', 'Status', 'Final rating', 'Weighted score', 'Acknowledged'],
                 builder: ->(c) {
                   WkPerformanceReview.includes(:employee, :reviewer, :cycle).order(:id => :desc).to_a.map do |r|
                     d = r.submitted_at.present? ? r.submitted_at.to_date : nil
                     next nil if d.present? && (d < c[:from] || d > c[:to])
                     cyc = r.cycle
                     [r.employee&.name.to_s, r.employee.present? ? dept_name(r.employee) : '', cyc.present? ? cyc.name.to_s : '',
                      cyc.present? ? "#{cyc.starts_on} - #{cyc.ends_on}" : '', r.status, r.rating.to_s, r.score.to_s,
                      r.status == 'acknowledged' ? 'Yes' : 'No']
                   end.compact
                 }),
            Report.new(slug: 'performance_by_department', title: 'Performance by department', category: 'Performance',
                 filters: :period, dims: [:department, :location],
                 columns: ['Department', 'Reviews', 'Shared', 'Average rating', 'Complete'],
                 builder: ->(_c) {
                   grouped = Hash.new { |h, k| h[k] = [] }
                   WkPerformanceReview.includes(:employee).to_a.each do |r|
                     key = r.employee.present? ? dept_name(r.employee) : ''
                     grouped[key] << r
                   end
                   grouped.map do |d, list|
                     rated = list.reject { |r| r.rating.nil? }
                     avg = rated.empty? ? 0.0 : (rated.sum { |r| r.rating.to_f } / rated.size).round(2)
                     [d.to_s.empty? ? '(none)' : d, list.size, list.count { |r| r.status == 'acknowledged' }, avg,
                      list.count { |r| %w[submitted acknowledged].include?(r.status) }]
                   end
                 }),
            Report.new(slug: 'performance_goal_completion', title: 'Goal completion', category: 'Performance',
                 filters: :period, dims: [:department, :location],
                 columns: ['Department', 'Goals', 'Done', 'Weighted goals', 'Goal achievement (%)'],
                 builder: ->(_c) {
                   WkPerformanceGoal.all.to_a.group_by { |g| dept_label(g.department_id) }.map do |dept, list|
                     weighted = list.count { |g| g.weightage.to_f > 0 }
                     done = list.count { |g| g.status == 'achieved' }
                     pct = list.empty? ? 0.0 : (list.sum { |g| g.progress.to_f } / list.size).round(1)
                     [dept, list.size, done, weighted, "#{pct} %"]
                   end
                 }),
            Report.new(slug: 'performance_overdue_reviews', title: 'Overdue reviews', category: 'Performance',
                 filters: nil, dims: [:department, :location], columns: ['Employee', 'Cycle', 'Status', 'Due', 'Days overdue'],
                 builder: ->(c) {
                   WkPerformanceReview.includes(:employee, :cycle).where.not(:due_on => nil)
                                      .where('due_on < ?', c[:as_of]).where.not(:status => 'submitted').to_a.map do |r|
                     [r.employee&.name.to_s, r.cycle&.name.to_s, r.status,
                      r.due_on.strftime('%m/%d/%Y'), (c[:as_of] - r.due_on).to_i]
                   end
                 }),
            Report.new(slug: 'performance_improvement_plans', title: 'Improvement plans', category: 'Performance',
                 filters: :period, dims: [:department, :location],
                 columns: ['Employee', 'Title', 'Status', 'Start', 'End', 'Objectives met', 'Outcome'],
                 builder: ->(_c) {
                   WkPerformancePlan.includes(:employee).order(:id => :desc).to_a.map do |p|
                     [p.employee&.name.to_s, p.title, p.status,
                      p.period_start.present? ? p.period_start.to_s : '', p.period_end.present? ? p.period_end.to_s : '',
                      "#{p.objectives_met}/#{p.objectives_total}",
                      p.status == 'completed' ? 'Completed' : 'In progress']
                   end
                 }),
      Report.new(slug: 'performance_salary_recommendations', title: 'Salary revision recommendations', category: 'Performance',
                 filters: :period, dims: [:department, :location], columns: ['Employee', 'Cycle', 'Outcome', 'Status'],
                 builder: ->(_c) {
                   WkPerformanceRecommendation.includes(:employee, :cycle).order(:id => :desc).to_a.map do |rec|
                     [rec.employee&.name.to_s, rec.cycle&.name.to_s, rec.outcome, rec.status]
                   end
                 }),

      Report.new(slug: 'expense_by_employee', title: 'Expenses by employee', category: 'Expenses',
                 filters: :period, dims: [:department, :location], columns: ['Employee', 'Claims', 'Total', 'Outstanding'],
                 builder: ->(c) {
                   WkExpenseReport.includes(:user).where(:created_at => c[:from].beginning_of_day..c[:to].end_of_day).to_a
                                  .group_by(&:user_id).map do |_uid, list|
                     [list.first.user&.name.to_s, list.size, list.sum { |x| x.total.to_f }.round(2), list.sum { |x| x.outstanding.to_f }.round(2)]
                   end
                 }),
      Report.new(slug: 'expense_by_department', title: 'Expenses by department', category: 'Expenses',
                 filters: :period, dims: [:department, :location], columns: ['Department', 'Claims', 'Total'],
                 builder: ->(c) {
                   grouped = Hash.new { |h, k| h[k] = { :claims => 0, :total => 0.0 } }
                   WkExpenseReport.includes(:user).where(:created_at => c[:from].beginning_of_day..c[:to].end_of_day).to_a.each do |r|
                     key = r.user.present? ? dept_name(r.user) : ''
                     grouped[key][:claims] += 1
                     grouped[key][:total] += r.total.to_f
                   end
                   grouped.map { |d, v| [d.to_s.empty? ? '(none)' : d, v[:claims], v[:total].round(2)] }
                 }),
      Report.new(slug: 'expense_by_project', title: 'Expenses by project', category: 'Expenses',
                 filters: :period, dims: [:department, :location], columns: ['Project', 'Entries', 'Total'],
                 builder: ->(c) {
                   WkExpenseEntry.where(:spent_on => c[:from]..c[:to]).to_a.group_by(&:project_id).map do |pid, list|
                     [Project.where(:id => pid).pluck(:name).first.to_s, list.size, list.sum { |e| e.amount.to_f }.round(2)]
                   end
                 }),
      Report.new(slug: 'expense_by_category', title: 'Expenses by category', category: 'Expenses',
                 filters: :period, dims: [:department, :location], columns: ['Category', 'Claims', 'Total'],
                 builder: ->(c) {
                   WkExpenseReport.where(:created_at => c[:from].beginning_of_day..c[:to].end_of_day).to_a
                                  .group_by { |r| r.title.to_s }.map { |t, list| [t, list.size, list.sum { |x| x.total.to_f }.round(2)] }
                 }),
      Report.new(slug: 'expense_monthly', title: 'Monthly expenses', category: 'Expenses',
                 filters: :period, dims: [:department, :location], columns: ['Month', 'Claims', 'Total'],
                 builder: ->(c) {
                   WkExpenseReport.where(:created_at => c[:from].beginning_of_day..c[:to].end_of_day).to_a
                                  .group_by { |r| r.created_at.strftime('%Y-%m') }
                                  .sort.map { |m, list| [m, list.size, list.sum { |x| x.total.to_f }.round(2)] }
                 }),
      Report.new(slug: 'expense_annual', title: 'Annual expenses', category: 'Expenses',
                 filters: :period, dims: [:department, :location], columns: ['Year', 'Claims', 'Total'],
                 builder: ->(c) {
                   WkExpenseReport.where(:created_at => c[:from].beginning_of_day..c[:to].end_of_day).to_a
                                  .group_by { |r| r.created_at.strftime('%Y') }
                                  .sort.map { |y, list| [y, list.size, list.sum { |x| x.total.to_f }.round(2)] }
                 }),

      Report.new(slug: 'payroll_summary', title: 'Monthly payroll summary', category: 'Payroll',
                 filters: :period, dims: [], columns: ['Period', 'Payslips', 'Gross', 'Deductions', 'Net'],
                 builder: ->(c) {
                   WkPayslip.where(:created_at => c[:from].beginning_of_day..c[:to].end_of_day).to_a
                            .group_by(&:period_name).map do |period, list|
                     [period, list.size, list.sum { |p| p.gross.to_f }.round(2),
                      list.sum { |p| p.deductions.to_f }.round(2), list.sum { |p| p.net.to_f }.round(2)]
                   end
                 }),
      Report.new(slug: 'payroll_by_employee', title: 'Salary by employee', category: 'Payroll',
                 filters: :period, dims: [:department], columns: ['Employee', 'Period', 'Gross', 'Net', 'Status'],
                 builder: ->(c) {
                   WkPayslip.includes(:user).where(:created_at => c[:from].beginning_of_day..c[:to].end_of_day).to_a.map do |p|
                     [p.user&.name.to_s, p.period_name, p.gross.to_s, p.net.to_s, p.status]
                   end
                 }),
      Report.new(slug: 'payroll_department_cost', title: 'Payroll cost by department', category: 'Payroll',
                 filters: :period, dims: [:department], columns: ['Department', 'Payslips', 'Gross', 'Net'],
                 builder: ->(c) {
                   grouped = Hash.new { |h, k| h[k] = { :n => 0, :gross => 0.0, :net => 0.0 } }
                   WkPayslip.includes(:user).where(:created_at => c[:from].beginning_of_day..c[:to].end_of_day).to_a.each do |p|
                     key = p.user.present? ? dept_name(p.user) : ''
                     grouped[key][:n] += 1
                     grouped[key][:gross] += p.gross.to_f
                     grouped[key][:net] += p.net.to_f
                   end
                   grouped.map { |d, v| [d.to_s.empty? ? '(none)' : d, v[:n], v[:gross].round(2), v[:net].round(2)] }
                 }),
      Report.new(slug: 'payroll_earnings', title: 'Earnings by component', category: 'Payroll',
                 filters: :period, dims: [:department], columns: ['Component', 'Code', 'Kind', 'Amount'],
                 builder: ->(_c) {
                   WkCompensationComponent.where(:kind => 'earning').order(:sort_order).to_a.map do |comp|
                     [comp.name, comp.code, comp.kind, comp.default_amount.to_s]
                   end
                 }),
      Report.new(slug: 'payroll_deductions', title: 'Deductions by component', category: 'Payroll',
                 filters: :period, dims: [:department], columns: ['Component', 'Code', 'Kind', 'Percent'],
                 builder: ->(_c) {
                   WkCompensationComponent.where(:kind => 'deduction').order(:sort_order).to_a.map do |comp|
                     [comp.name, comp.code, comp.kind, comp.percent.to_s]
                   end
                 }),
      Report.new(slug: 'payroll_salary_revisions', title: 'Salary revisions', category: 'Payroll',
                 filters: :period, dims: [:department], columns: ['Employee', 'Effective from', 'Basis', 'Base amount', 'Currency', 'Status'],
                 builder: ->(c) {
                   WkCompensationRevision.includes(:employee).where(:effective_from => c[:from]..c[:to]).to_a.map do |r|
                     [r.employee&.name.to_s, r.effective_from.to_s, r.pay_basis, r.base_amount.to_s, r.currency, r.status]
                   end
                 }),
      Report.new(slug: 'payroll_variance', title: 'Payroll variance', category: 'Payroll',
                 filters: :period, dims: [:department], columns: ['Period', 'Gross', 'Variance from previous'],
                 builder: ->(c) {
                   rows = []
                   previous = nil
                   WkPayslip.where(:created_at => c[:from].beginning_of_day..c[:to].end_of_day).to_a
                            .group_by(&:period_name).sort.each do |period, list|
                     gross = list.sum { |p| p.gross.to_f }
                     variance = previous.nil? ? 0.0 : (gross - previous)
                     rows << [period, gross.round(2), variance.round(2)]
                     previous = gross
                   end
                   rows
                 }),
      Report.new(slug: 'payroll_annual_compensation', title: 'Annual compensation', category: 'Payroll',
                 filters: :period, dims: [:department], columns: ['Employee', 'Pay basis', 'Base amount', 'Currency', 'Annualised'],
                 builder: ->(c) {
                   WkCompensationRevision.includes(:employee).order(:id => :asc).to_a.group_by(&:employee_id).values.map do |list|
                     latest = list.max_by(&:effective_from)
                     annual = case latest.pay_basis
                              when 'monthly' then latest.base_amount.to_f * 12
                              when 'hourly' then latest.base_amount.to_f * (latest.hours_per_period.to_f.zero? ? 173.33 : latest.hours_per_period.to_f) * 12
                              when 'daily' then latest.base_amount.to_f * 21 * 12
                              else latest.base_amount.to_f
                              end
                     [latest.employee&.name.to_s, latest.pay_basis, latest.base_amount.to_s, latest.currency, annual.round(2)]
                   end
                 }),

            Report.new(slug: 'holiday_summary', title: 'Holiday summary', category: 'Leave and holidays',
                 filters: :period, dims: [], columns: ['Holiday calendar', 'Category', 'Holidays', 'Holiday days'],
                 builder: ->(c) {
                   range = c[:from]..c[:to]
                   WkHolidayCalendar.order(:name).to_a.map do |cal|
                     ids = cal.location_ids.to_s.split(',').map(&:to_i).reject(&:zero?)
                     holidays = WkPublicHoliday.where(:holiday_date => range).to_a.select do |h|
                       ids.empty? ? h.location_id.blank? : ids.include?(h.location_id.to_i)
                     end
                     [cal.name, 'Public holiday', holidays.size, holidays.count { |h| !h.is_optional }]
                   end
                 }),
            Report.new(slug: 'upcoming_holidays', title: 'Upcoming holidays', category: 'Leave and holidays',
                 filters: :as_of, dims: [], columns: ['Start date', 'End date', 'Holiday', 'Category', 'Holiday calendar', 'Holiday days', 'Applies to'],
                 builder: ->(c) {
                   WkPublicHoliday.where('holiday_date >= ?', c[:as_of]).order(:holiday_date).limit(200).to_a.map do |h|
                     [h.holiday_date.strftime('%m/%d/%Y'), h.holiday_date.strftime('%m/%d/%Y'), h.description.to_s,
                      h.is_optional ? 'Optional holiday' : 'Public holiday', holiday_calendar_name(h.location_id), 1,
                      h.location_id.present? ? loc_name_by_id(h.location_id) : I18n.t(:label_wk_all_locations)]
                   end
                 }),
            Report.new(slug: 'holidays_by_location', title: 'Holiday calendars by office', category: 'Leave and holidays',
                 filters: :period, dims: [:location],
                 columns: ['Location', 'Country', 'State or region', 'Primary calendar', 'Additional calendars', 'Holidays', 'Holiday days'],
                 builder: ->(c) {
                   WkLocation.order(:name).to_a.map do |loc|
                     list = WkPublicHoliday.where(:location_id => loc.id, :holiday_date => c[:from]..c[:to]).to_a
                     cal = holiday_calendar_for(loc.id)
                     addr = loc.address_id.present? ? WkAddress.where(:id => loc.address_id).first : nil
                     [loc.name, addr.present? ? addr.country.to_s : '', addr.present? ? addr.state.to_s : '',
                      cal.present? ? cal.name.to_s : '', '', list.size, list.count { |h| !h.is_optional }]
                   end
                 }),
            Report.new(slug: 'holidays_by_country', title: 'Holiday calendars by country', category: 'Leave and holidays',
                 filters: :period, dims: [],
                 columns: ['Country', 'Holiday calendars', 'Holidays', 'Holiday days'],
                 builder: ->(c) {
                   rows = {}
                   WkPublicHoliday.where(:holiday_date => c[:from]..c[:to]).to_a.each do |h|
                     country = holiday_country(h.location_id)
                     rows[country] ||= { :calendars => {}, :holidays => 0, :days => 0 }
                     rows[country][:calendars][holiday_calendar_name(h.location_id)] = true
                     rows[country][:holidays] += 1
                     rows[country][:days] += 1 unless h.is_optional
                   end
                   rows.map { |country, v| [country, v[:calendars].size, v[:holidays], v[:days]] }
                 }),
            Report.new(slug: 'holiday_distribution_by_department', title: 'Holiday distribution by department', category: 'Leave and holidays',
                 filters: :period, dims: [:department, :location],
                 columns: ['Department', 'Employees', 'Holiday days', 'Average per employee', 'Fewest', 'Most'],
                 builder: ->(c) {
                   emps = employees(c)
                   grouped = emps.group_by { |u| dept_name(u) }
                   grouped.map do |d, list|
                     counts = list.map { |u| WkLeaveRule.public_holiday_dates(u.id, c[:from], c[:to]).size }
                     total = counts.sum
                     avg = list.empty? ? 0.0 : (total.to_f / list.size).round(1)
                     [d.to_s.empty? ? '(none)' : d, list.size, total, avg, counts.min.to_i, counts.max.to_i]
                   end
                 }),
            Report.new(slug: 'employee_holidays', title: 'Holiday calendar per employee', category: 'Leave and holidays',
                 filters: :period, dims: [:department, :location],
                 columns: ['Employee', 'Employee number', 'Department', 'Date', 'Holiday', 'Category', 'Day share', 'Reason'],
                 builder: ->(c) {
                   rows = []
                   employees(c).each do |u|
                     WkLeaveRule.public_holiday_dates(u.id, c[:from], c[:to]).sort.each do |d|
                       holiday = WkPublicHoliday.where(:holiday_date => d).order(:id).first
                       category = holiday.present? && holiday.is_optional ? 'Optional holiday' : 'Public holiday'
                       rows << [u.name, emp_number(u), dept_name(u), d.strftime('%m/%d/%Y'),
                                holiday.present? ? holiday.description.to_s : '', category, 'Full day', 'Holiday calendar']
                     end
                   end
                   rows
                 }),
      Report.new(slug: 'holiday_selections', title: 'Optional holiday selections', category: 'Leave and holidays',
                 filters: :period, dims: [:department, :location], columns: ['Employee', 'Holiday', 'Date', 'State', 'Note'],
                 note: 'Only holidays flagged optional can be selected; an optional holiday that is not selected does not ' \
                       'count as a holiday for that employee.',
                 builder: ->(c) {
                   names = User.pluck(:id, :firstname, :lastname).map { |id, f, l| [id, "#{f} #{l}"] }.to_h
                   WkHolidaySelection.where(:year => c[:as_of].year).order(:user_id).map do |sel|
                     holiday = WkPublicHoliday.find_by(:id => sel.holiday_id)
                     [names[sel.user_id].to_s, holiday.present? ? holiday.description.to_s : '', holiday.present? ? holiday.holiday_date.to_s : '',
                      sel.state.to_s, sel.note.to_s]
                   end
                 }),
      Report.new(slug: 'holiday_occurrences', title: 'Holiday occurrences per employee', category: 'Leave and holidays',
                 filters: :period, columns: ['Employee', 'Date', 'Holiday', 'Source'],
                 note: 'Resolved the same way leave day counting resolves them: calendar assignment, optional selections ' \
                       'and per-employee overrides applied.',
                 builder: ->(c) {
                   rows = []
                   employees(c).each do |u|
                     dates = WkLeaveRule.public_holiday_dates(u.id, c[:from], c[:to]).sort
                     overrides = WkHolidayOverride.between(c[:from], c[:to]).where(:user_id => u.id).index_by { |o| o.override_date.to_date }
                     dates.each do |d|
                       holiday = WkPublicHoliday.where(:holiday_date => d).order(:id).first
                       source = if overrides.key?(d)
                                  overrides[d].state == 'workday' ? 'override' : 'override'
                                elsif holiday.present? && holiday.is_optional
                                  'optional selection'
                                else
                                  'calendar'
                                end
                       rows << [u.name, d.to_s, holiday.present? ? holiday.description.to_s : '', source]
                     end
                   end
                   rows
                 }),
      Report.new(slug: 'holiday_changes', title: 'Holiday changes and history', category: 'Leave and holidays',
                 filters: :period, dims: [], columns: ['Date', 'Holiday', 'Changed on', 'Changed by'],
                 builder: ->(c) {
                   WkPublicHoliday.where(:updated_at => c[:from].beginning_of_day..c[:to].end_of_day).to_a.map do |h|
                     by = h.updated_by_user_id.present? ? User.where(:id => h.updated_by_user_id).pluck(:firstname, :lastname).map { |f, l| "#{f} #{l}" }.first.to_s : ''
                     [h.holiday_date.to_s, h.description.to_s, h.updated_at.to_date.to_s, by]
                   end
                 }),

            Report.new(slug: 'data_quality', title: 'Data quality', category: 'Data quality',
                 filters: nil, dims: [:department, :location], columns: ['Check', 'Count', 'Share'],
                 footer_label: I18n.t(:label_wk_current_employees),
                 footer: ->(c) { [I18n.t(:label_wk_current_employees), employees(c).size, DASH] },
                 builder: ->(c) {
                   emps = employees(c)
                   total = emps.size
                   wk_index = wk_users_index
                   counts = [
                     ['Without department', emps.count { |u| wk_index[u.id].nil? || wk_index[u.id].department_id.blank? }],
                     ['Without manager', emps.count { |u| u.parent_id.blank? }],
                     ['Without position', emps.count { |u| wk_index[u.id].nil? || wk_index[u.id].position_id.blank? }],
                     ['Without location', emps.count { |u| wk_index[u.id].nil? || wk_index[u.id].location_id.blank? }],
                     ['Without employee number', emps.count { |u| wk_index[u.id].nil? || wk_index[u.id].employee_id.blank? }]
                   ]
                   counts.map { |label, n| [label, n, "#{total.zero? ? 0.0 : (n * 100.0 / total).round(1)} %"] }
                 }),
      Report.new(slug: 'employee_qualifications', title: 'Employee qualifications', category: 'Workforce',
                 filters: :as_of, columns: ['Employee', 'Qualification', 'Kind', 'Institution', 'Issued', 'Expires', 'Status'],
                 builder: ->(c) {
                   names = User.pluck(:id, :firstname, :lastname).map { |id, f, l| [id, "#{f} #{l}"] }.to_h
                   WkEmployeeQualification.recent.map do |q|
                     [names[q.user_id].to_s, q.name.to_s, q.kind.to_s, q.institution.to_s,
                      q.issued_on.present? ? q.issued_on.to_s : '', q.expires_on.present? ? q.expires_on.to_s : '',
                      q.status_label(c[:as_of])]
                   end
                 }),

      Report.new(slug: 'wf_workforce_utilization', title: 'Workforce utilization', category: 'Workforce planning',
                 filters: :period, dims: [:department, :location], columns: ['Employee', 'Employee number', 'Department', 'Capacity (h)', 'Leave (h)',
                                             'Allocated (h)', 'Logged (h)', 'Utilization', 'Status'],
                 builder: ->(c) {
                   weeks = [(c[:to] - c[:from]).to_i + 1, 1].max / 7.0
                   employees(c).map do |u|
                     capacity = weeks * 40.0
                     leave = leave_days_in(c, u.id) * 8.0
                     alloc = allocations_in(c, u.id).sum { |a| a.allocation_percent.to_f } / 100.0 * capacity
                     logged = hours_in(c, u.id)
                     utilization = capacity.zero? ? 0.0 : (logged / capacity * 100).round(1)
                     [u.name, emp_number(u), dept_name(u), capacity.round(1), leave.round(1), alloc.round(1),
                      logged.round(1), "#{utilization} %", alloc > capacity ? 'Overallocated' : 'OK']
                   end
                 }),
            Report.new(slug: 'wf_employee_availability', title: 'Employee availability', category: 'Workforce planning',
                 filters: :period, dims: [:department, :location],
                 columns: ['Employee', 'Employee number', 'Department', 'Designation', 'Reporting manager', 'Weekly capacity (h)',
                           'Allocated (h)', 'Leave (h)', 'Remaining capacity (h)', 'Availability', 'Status'],
                 builder: ->(c) {
                   weeks = [(c[:to] - c[:from]).to_i + 1, 1].max / 7.0
                   employees(c).map do |u|
                     wk = wk_users_index[u.id]
                     pct = allocated_percent(c, u.id)
                     capacity = weeks * 40.0
                     allocated = pct / 100.0 * capacity
                     leave = leave_days_in(c, u.id) * 8.0
                     remaining = [capacity - allocated - leave, 0].max
                     availability = capacity.zero? ? 0.0 : (remaining / capacity * 100).round(1)
                     position = wk.present? && wk.position_id.present? ? dept_label(wk.position_id) : ''
                     manager = u.parent_id.present? ? user_name(u.parent_id) : ''
                     status = pct > 100 ? 'Overallocated' : (pct >= 100 ? 'Fully allocated' : 'Available')
                     [u.name, emp_number(u), dept_name(u), position, manager, 40.0, allocated.round(1), leave.round(1),
                      remaining.round(1), "#{availability} %", status]
                   end
                 }),
            Report.new(slug: 'wf_project_allocation', title: 'Project resource allocation', category: 'Workforce planning',
                 filters: :period, dims: [:department, :location],
                 columns: ['Project', 'Employee', 'Department', 'Role in project', 'Planned start', 'Planned end', 'Allocation %',
                           'Planned hours', 'Planned in period (h)', 'Status', 'Critical member'],
                 note: 'Wrap-up risk flags a project whose allocations end inside the workforce settings milestone window ' \
                       'with less than the milestone minimum percent allocated.',
                 builder: ->(c) {
                   weeks = [(c[:to] - c[:from]).to_i + 1, 1].max / 7.0
                   WkWorkforceAllocation.all.to_a.select { |a| a.start_on <= c[:to] && (a.end_on.nil? || a.end_on >= c[:from]) }
                                        .map do |a|
                     [Project.where(:id => a.project_id).pluck(:name).first.to_s, user_name(a.employee_id),
                      dept_label(WkUser.where(:user_id => a.employee_id).pluck(:department_id).first),
                      a.role_name.to_s, a.start_on.to_s, a.end_on.present? ? a.end_on.to_s : '',
                      "#{a.allocation_percent.to_f.round(1)} %", a.allocated_hours.to_f.round(1),
                      (a.allocation_percent.to_f / 100.0 * weeks * 40.0).round(1), a.status,
                      a.critical ? 'Yes' : 'No']
                   end
                 }),
            Report.new(slug: 'wf_employee_workload', title: 'Employee workload', category: 'Workforce planning',
                 filters: :period, dims: [:department, :location],
                 columns: ['Employee', 'Department', 'Open issues', 'Estimated (h)', 'Allocated (h)', 'Logged (h)',
                           'Remaining planned (h)', 'Billable (h)', 'Overtime (h)'],
                 note: 'Status uses the workforce settings: overallocation tolerance, fully allocated percent and underutilized percent.',
                 builder: ->(c) {
                   weeks = [(c[:to] - c[:from]).to_i + 1, 1].max / 7.0
                   field_id = wf_setting('wf_billable_field_id', nil).to_i
                   employees(c).map do |u|
                     issues = Issue.open.where(:assigned_to_id => u.id).to_a
                     estimated = issues.sum { |i| i.estimated_hours.to_f }
                     allocated = allocations_in(c, u.id).sum { |a| a.allocation_percent.to_f } / 100.0 * weeks * 40.0
                     logged = hours_in(c, u.id)
                     billable = if field_id > 0
                                  TimeEntry.where(:user_id => u.id, :spent_on => c[:from]..c[:to])
                                           .joins("INNER JOIN custom_values cv ON cv.customized_type = 'TimeEntry' AND cv.customized_id = time_entries.id")
                                           .where('cv.custom_field_id = ?', field_id).sum(:hours).to_f
                                else
                                  logged
                                end
                     capacity = weeks * 40.0
                     [u.name, dept_name(u), issues.size, estimated.round(1), allocated.round(1), logged.round(1),
                      [estimated - logged, 0].max.round(1), billable.round(1), [logged - capacity, 0].max.round(1)]
                   end
                 }),
            Report.new(slug: 'wf_planned_vs_actual', title: 'Planned vs actual hours', category: 'Workforce planning',
                 filters: :period, dims: [:department, :location],
                 columns: ['Project', 'Employee', 'Planned (h)', 'Actual (h)', 'Difference (h)', 'Actual vs planned'],
                 note: 'When a billable custom field is set in the workforce settings only entries carrying that field are ' \
                       'logged hours; the low and high percent thresholds set the status flags.',
                 builder: ->(c) {
                   weeks = [(c[:to] - c[:from]).to_i + 1, 1].max / 7.0
                   rows = []
                   WkWorkforceAllocation.all.to_a.select { |a| a.start_on <= c[:to] && (a.end_on.nil? || a.end_on >= c[:from]) }
                                        .each do |a|
                     planned = a.allocation_percent.to_f / 100.0 * weeks * 40.0
                     actual = TimeEntry.where(:user_id => a.employee_id, :project_id => a.project_id,
                                              :spent_on => c[:from]..c[:to]).sum(:hours).to_f
                     ratio = planned.zero? ? 0.0 : (actual / planned * 100.0).round(1)
                     rows << [Project.where(:id => a.project_id).pluck(:name).first.to_s, user_name(a.employee_id),
                              planned.round(1), actual.round(1), (actual - planned).round(1), "#{ratio} %"]
                   end
                   rows
                 }),
      Report.new(slug: 'wf_leave_conflicts', title: 'Leave conflicts', category: 'Workforce planning',
                 filters: :period, dims: [:department, :location], columns: ['Employee', 'Project', 'From', 'To', 'Note'],
                 note: 'Recorded leave conflicts, plus the days where the number of teammates on leave reaches the ' \
                       'workforce settings team leave count or percent.',
                 builder: ->(c) {
                   rows = WkWorkforceConflict.includes(:employee, :project).where(:kind => 'leave_conflict').to_a.map do |x|
                     [x.employee&.name.to_s, x.project&.name.to_s, x.from_date.to_s, x.to_date.to_s, x.note.to_s]
                   end
                   min_count = wf_setting('wf_team_leave_count', 0).to_i
                   min_percent = wf_setting('wf_team_leave_percent', 0).to_f
                   if min_count > 0 || min_percent > 0
                     total = User.active.count
                     requests = WkLeaveReq.get_all.where(:wk_statuses => { :status => 'A' })
                                            .where('wk_leave_reqs.start_date <= ? AND wk_leave_reqs.end_date >= ?', c[:to], c[:from]).to_a
                     (c[:from]..c[:to]).each do |day|
                       on_leave = requests.select { |r| r.start_date.to_date <= day && r.end_date.to_date >= day }
                       count = on_leave.map(&:user_id).uniq.size
                       next if count.zero?
                       percent = total.zero? ? 0.0 : count * 100.0 / total
                       next unless (min_count > 0 && count >= min_count) || (min_percent > 0 && percent >= min_percent)
                       rows << ['(team)', '', day.to_s, day.to_s,
                                "#{count} on leave (#{percent.round(1)} % of #{total})"]
                     end
                   end
                   rows
                 }),
            Report.new(slug: 'wf_department_utilization', title: 'Department utilization', category: 'Workforce planning',
                 filters: :period, dims: [:department, :location],
                 columns: ['Department', 'Employees', 'Available', 'On leave', 'Capacity (h)', 'Allocated (h)', 'Logged (h)',
                           'Available capacity (h)', 'Utilization', 'Overallocated', 'Underutilized'],
                 builder: ->(c) {
                   weeks = [(c[:to] - c[:from]).to_i + 1, 1].max / 7.0
                   tolerance = wf_setting('wf_overallocation_tolerance', 0).to_f
                   low = wf_setting('wf_underutilized_percent', 50).to_f
                   grouped = Hash.new { |h, k| h[k] = { :n => 0, :available => 0, :on_leave => 0, :cap => 0.0,
                                                       :alloc => 0.0, :logged => 0.0, :over => 0, :under => 0 } }
                   employees(c).each do |u|
                     key = dept_path(u)
                     pct = allocated_percent(c, u.id)
                     g = grouped[key]
                     g[:n] += 1
                     g[:available] += 1 if pct < 100
                     g[:on_leave] += 1 if leave_days_in(c, u.id) > 0
                     g[:cap] += weeks * 40.0
                     g[:alloc] += pct / 100.0 * weeks * 40.0
                     g[:logged] += hours_in(c, u.id)
                     g[:over] += 1 if pct > 100 + tolerance
                     g[:under] += 1 if pct <= low
                   end
                   grouped.map do |d, v|
                     util = v[:cap].zero? ? 0.0 : (v[:alloc] / v[:cap] * 100).round(1)
                     [d.to_s.empty? ? '(none)' : d, v[:n], v[:available], v[:on_leave], v[:cap].round(1), v[:alloc].round(1),
                      v[:logged].round(1), [v[:cap] - v[:alloc], 0].max.round(1), "#{util} %", v[:over], v[:under]]
                   end
                 }),
      Report.new(slug: 'wf_overallocated_employees', title: 'Overallocated employees', category: 'Workforce planning',
                 filters: :period, dims: [:department, :location], columns: ['Employee', 'Allocated %', 'From', 'To'],
                 builder: ->(c) {
                   tolerance = wf_setting('wf_overallocation_tolerance', 0).to_f
                   employees(c).map do |u|
                     allocs = allocations_in(c, u.id)
                     pct = allocs.sum { |a| a.allocation_percent.to_f }
                     next nil if pct <= 100 + tolerance
                     from = allocs.map(&:start_on).min
                     to = allocs.map(&:end_on).compact.max
                     [u.name, pct.round(1), from.to_s, to.to_s]
                   end.compact
                 }),
      Report.new(slug: 'rp_resource_utilization', title: 'Resource planner utilization', category: 'Workforce planning',
                 filters: :period, columns: ['Employee', 'Capacity (h)', 'Booked (h)', 'Remaining (h)',
                                             'Utilization %', 'Status'],
                 note: 'Booked hours come from the planner: manual bookings, approved leave, public holidays, '                        'training sessions and project allocations against the employee working calendar.',
                 builder: ->(c) {
                   filters = { :user_ids => employees(c).map(&:id) }
                   WkPlannerCapacity.summary(c[:from], c[:to], filters)[:rows].map do |row|
                     user = User.find_by(:id => row[:user_id])
                     status = if row[:utilization] > 100.0
                                'Overbooked'
                              elsif row[:utilization] < 50.0
                                'Underused'
                              else
                                'OK'
                              end
                     [user&.name.to_s, row[:available], row[:planned], row[:remaining],
                      "#{row[:utilization]} %", status]
                   end
                 }),
      Report.new(slug: 'rp_project_fill_rate', title: 'Resource planner project fill rate', category: 'Workforce planning',
                 filters: :period, columns: ['Project', 'Employees', 'Booked (h)', 'Team capacity (h)', 'Fill rate'],
                 note: 'Fill rate is the hours booked on the project divided by the capacity of the employees who ' \
                       'booked on it in the period.',
                 builder: ->(c) {
                   from = c[:from].to_date
                   to = c[:to].to_date
                   filters = { :user_ids => employees(c).map(&:id) }
                   list = WkPlannerCapacity.entries(from, to, filters).select { |e| e.project_id.present? }
                   names = Project.where(:id => list.map(&:project_id).uniq).pluck(:id, :name).to_h
                   grouped = {}
                   list.each do |entry|
                     row = (grouped[entry.project_id] ||= { :name => names[entry.project_id].to_s, :hours => 0.0,
                                                            :users => [] })
                     row[:hours] += (from..to).sum { |date| WkPlannerCapacity.hours_on(entry, date) }
                     row[:users] << entry.user_id unless row[:users].include?(entry.user_id)
                   end
                   grouped.map do |_project_id, row|
                     capacity = row[:users].sum { |uid| (from..to).sum { |date| WkPlannerCapacity.day_capacity(uid, date) } }
                     fill = capacity.zero? ? 0.0 : (row[:hours] / capacity * 100.0).round(1)
                     [row[:name], row[:users].size, row[:hours].round(2), capacity.round(2), "#{fill} %"]
                   end.sort_by { |r| -r[2] }
                 })
    ]
  end
end
