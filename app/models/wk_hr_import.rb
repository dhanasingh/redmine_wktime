class WkHrImport
  Import = Struct.new(:slug, :title, :category, :columns, :importer, :note, :unsupported_reason, keyword_init: true)

  CATEGORIES = ['Organization', 'Employees and groups', 'Leave', 'Holidays', 'Onboarding',
                'Recruitment', 'Performance', 'Attendance', 'Training', 'Payroll', 'Expenses'].freeze

  def self.all
    @all ||= definitions
  end

  def self.find(slug)
    all.detect { |i| i.slug == slug.to_s }
  end

  def self.grouped
    CATEGORIES.map { |c| [c, all.select { |i| i.category == c }] }.reject { |_, list| list.empty? }
  end

  def self.supported?(import)
    import.unsupported_reason.blank?
  end

  # ---------- helpers ----------
  def self.user_by_number(number)
    return nil if number.blank?
    wk = WkUser.find_by(:employee_id => number.to_s.strip)
    wk.present? ? User.find_by(:id => wk.user_id) : nil
  end

  def self.wk_user_for(user)
    WkUser.find_or_initialize_by(:user_id => user.id)
  end

  def self.enum_by_code(enum_type, code)
    WkCrmEnumeration.find_by(:enum_type => enum_type, :name => code.to_s.strip)
  end

  def self.dept_enum(name)
    return nil if name.blank?
    WkCrmEnumeration.where(:enum_type => 'DP').find_by(:name => name.to_s.strip)
  end

  # Resolves the target of a holiday assignment or training requirement rule to
  # a single id.
  def self.holiday_target_id(kind, value)
    text = value.to_s.strip
    return nil if text.empty?
    case kind
    when 'department' then dept_id(text)
    when 'location'
      loc = WkLocation.find_by(:name => text)
      loc.present? ? loc.id : nil
    when 'employee'
      user = user_by_number(text)
      user.present? ? user.id : nil
    end
  end

  # Human readable snapshot of the fields an employment change import can touch.
  def self.employment_snapshot(wk, user)
    name_of = lambda do |ids|
      list = Array(ids).compact
      return '' if list.empty?
      WkCrmEnumeration.where(:id => list).order(:id).pluck(:name).join(', ')
    end
    manager = user.present? && user.parent_id.present? ? User.where(:id => user.parent_id).pluck(:firstname, :lastname).map { |f, l| "#{f} #{l}" }.first.to_s : ''
    { 'department' => name_of.call([wk.department_id]),
      'position' => name_of.call([wk.position_id]),
      'job_grade' => name_of.call([wk.job_grade_id]),
      'cost_center' => name_of.call([wk.cost_center_id]),
      'location' => wk.location_id.present? ? WkLocation.where(:id => wk.location_id).pluck(:name).first.to_s : '',
      'employment_type' => wk.employment_type.to_s,
      'employment_status' => user.present? ? (user.status == User::STATUS_ACTIVE ? 'active' : 'locked') : '',
      'fte' => wk.fte.to_s,
      'manager' => manager }
  end

  # Creates the Redmine issue a leave type is backed by and registers it in the
  # leave_settings list (the same format the leave admin screen writes).
  def self.create_leave_type_issue(name, errors)
    template = WkLeaveTypeSetting.joins('INNER JOIN issues i ON i.id = wk_leave_type_settings.issue_id').order('i.id DESC').first
    project = template.present? ? Issue.find_by(:id => template.issue_id)&.project : nil
    tracker = template.present? ? Issue.find_by(:id => template.issue_id)&.tracker : nil
    project ||= Project.active.order(:id).first
    if project.nil?
      errors << "Row #{name}: no project exists to hold the leave type issue"
      return nil
    end
    tracker ||= project.trackers.order(:id).first || Tracker.order(:id).first
    if tracker.nil?
      errors << "Row #{name}: no tracker exists for the leave type issue"
      return nil
    end
    issue = Issue.new(:project => project, :tracker => tracker, :author => User.current, :subject => name,
                      :status => IssueStatus.order(:id).first, :priority => IssuePriority.order(:id).first)
    begin
      issue.save
    rescue StandardError => e
      # Another plugin reacting to the commit can raise after the row is written
      # (the full text search plugin needs pgroonga); the issue itself exists.
      Rails.logger.error "Leave type issue #{name} raised: #{e.class}: #{e.message}"
    end
    unless issue.id.present?
      errors << "Row #{name}: #{issue.errors.full_messages.join(', ')}"
      return nil
    end
    register_leave_type_issue(issue.id)
    issue
  end

  def self.register_leave_type_issue(issue_id)
    setting = WkSetting.where(:name => 'leave_settings').first || WkSetting.new(:name => 'leave_settings')
    ids = []
    if setting.value.present?
      begin
        ids = JSON.parse(setting.value).map { |entry| entry.to_s.split('|').first.to_i }.reject { |id| id <= 0 }
      rescue JSON::ParserError
        ids = []
      end
    end
    ids << issue_id unless ids.include?(issue_id)
    setting.value = ids.map { |id| "#{id}||" }.to_json
    setting.save
  end

  def self.dept_id(name)
    dept = dept_enum(name)
    dept.present? ? dept.id : nil
  end

  def self.issue_by_leave_code(code)
    setting = WkLeaveTypeSetting.find_by(:code => code.to_s.strip)
    return setting.issue if setting.present?
    Issue.find_by(:subject => code.to_s.strip)
  end

  def self.parse_bool(value)
    ['1', 'true', 'yes', 'y', 'on'].include?(value.to_s.strip.downcase)
  end

  def self.parse_date(value)
    return nil if value.blank?
    Date.parse(value.to_s.strip)
  rescue ArgumentError
    nil
  end

  # Audience rows for an announcement import: the codes in the column that
  # matches audience_kind are resolved to the ids WkAnnouncementAudience stores.
  def self.add_announcement_audiences(announcement, kind, row, errors)
    column = case kind
             when 'department' then 'department_codes'
             when 'location' then 'location_codes'
             when 'project' then 'project_identifiers'
             when 'group' then 'group_codes'
             when 'manager' then 'team_manager_numbers'
             end
    return if column.nil?
    text = row[column].to_s
    tokens = text.include?('|') ? text.split('|') : text.split(' ')
    tokens.each do |token|
      token = token.strip
      next if token.empty?
      audience_id = case kind
                    when 'department' then dept_enum(token)&.id
                    when 'location' then WkLocation.find_by(:name => token)&.id
                    when 'project' then Project.find_by(:identifier => token)&.id
                    when 'group' then Group.find_by(:lastname => token)&.id
                    when 'manager'
                      wk_user = WkUser.find_by(:employee_id => token)
                      wk_user.present? ? wk_user.user_id : nil
                    end
      if audience_id.nil?
        errors << "Announcement #{announcement.title}: #{kind} #{token} not found"
        next
      end
      WkAnnouncementAudience.find_or_create_by(:announcement_id => announcement.id, :audience_type => kind,
                                               :audience_id => audience_id)
    end
  end

  def self.run(import, rows)
    import.importer.call(rows)
  end

  def self.result(created, skipped, errors = [])
    { :created => created, :skipped => skipped, :errors => errors }
  end

  # ---------- definitions ----------
  def self.definitions
    [
      Import.new(slug: 'departments', title: 'Departments', category: 'Organization',
                 columns: [['name', true, 'Sales Europe'], ['status', false, 'active']],
                 note: 'Departments are CRM enumerations (type DP). That table has no code, parent, kind or head field, ' \
                       'so those template columns are not part of this import.',
                 importer: ->(rows) {
                   created = 0
                   skipped = 0
                   rows.each do |r|
                     name = r['name'].to_s.strip
                     if name.empty?
                       skipped += 1
                       next
                     end
                     entry = WkCrmEnumeration.find_or_initialize_by(:enum_type => 'DP', :name => name)
                     entry.active = r['status'].to_s.strip.downcase != 'inactive'
                     entry.save ? created += 1 : skipped += 1
                   end
                   result(created, skipped)
                 }),
      Import.new(slug: 'locations', title: 'Locations', category: 'Organization',
                 columns: [['name', true, 'Berlin'], ['location_type', false, 'Office1'], ['address', false, ''],
                           ['city', false, 'Berlin'], ['state', false, ''], ['country', false, 'Germany'],
                           ['is_default', false, 'false'], ['is_main', false, 'false']],
                 note: 'A location must carry a location type; when the location_type column is empty the default ' \
                       'LT enumeration is used. Address columns are stored in the location address record.',
                 importer: ->(rows) {
                   created = 0
                   skipped = 0
                   errors = []
                   default_type = WkCrmEnumeration.where(:enum_type => 'LT').order(:position, :id).first
                   rows.each do |r|
                     name = r['name'].to_s.strip
                     if name.empty?
                       skipped += 1
                       next
                     end
                     loc = WkLocation.find_or_initialize_by(:name => name)
                     type = WkCrmEnumeration.where(:enum_type => 'LT').find_by(:name => r['location_type'].to_s.strip)
                     type ||= loc.location_type if loc.location_type_id.present?
                     type ||= default_type
                     if type.nil?
                       skipped += 1
                       errors << "Row #{name}: no location type exists; create one under CRM enumerations first"
                       next
                     end
                     loc.location_type_id = type.id
                     if ['address', 'city', 'state', 'country'].any? { |k| r[k].present? }
                       addr = loc.address_id.present? ? (WkAddress.find_by(:id => loc.address_id) || WkAddress.new) : WkAddress.new
                       addr.address1 = r['address'].to_s.strip if r['address'].present?
                       addr.city = r['city'].to_s.strip if r['city'].present?
                       addr.state = r['state'].to_s.strip if r['state'].present?
                       addr.country = r['country'].to_s.strip if r['country'].present?
                       loc.address_id = addr.id if addr.save
                     end
                     loc.is_default = parse_bool(r['is_default'])
                     loc.is_main = parse_bool(r['is_main'])
                     loc.save ? created += 1 : skipped += 1
                   end
                   result(created, skipped, errors)
                 }),
      Import.new(slug: 'positions', title: 'Positions', category: 'Organization',
                 columns: [['title', true, 'Developer'], ['status', false, 'active']],
                 note: 'Positions are CRM enumerations (type PS); the enumeration table has no code, department or ' \
                       'job grade field, so those template columns are not part of this import.',
                 importer: ->(rows) {
                   created = 0
                   skipped = 0
                   rows.each do |r|
                     name = r['title'].to_s.strip
                     if name.empty?
                       skipped += 1
                       next
                     end
                     entry = WkCrmEnumeration.find_or_initialize_by(:enum_type => 'PS', :name => name)
                     entry.active = r['status'].to_s.strip.downcase != 'inactive'
                     entry.save ? created += 1 : skipped += 1
                   end
                   result(created, skipped)
                 }),
      Import.new(slug: 'job_grades', title: 'Job grades', category: 'Organization',
                 columns: [['name', true, 'Level 3'], ['rank', true, '3'], ['status', false, 'active']],
                 note: 'Job grades are CRM enumerations (type JG); the rank is stored as the enumeration position.',
                 importer: ->(rows) {
                   created = 0
                   skipped = 0
                   rows.each do |r|
                     name = r['name'].to_s.strip
                     if name.empty?
                       skipped += 1
                       next
                     end
                     entry = WkCrmEnumeration.find_or_initialize_by(:enum_type => 'JG', :name => name)
                     entry.position = r['rank'].to_i if r['rank'].present?
                     entry.active = r['status'].to_s.strip.downcase != 'inactive'
                     entry.save ? created += 1 : skipped += 1
                   end
                   result(created, skipped)
                 }),
      Import.new(slug: 'cost_centers', title: 'Cost centers', category: 'Organization',
                 columns: [['name', true, 'Engineering'], ['status', false, 'active']],
                 note: 'Cost centers are CRM enumerations (type CC); the enumeration table has no code field.',
                 importer: ->(rows) {
                   created = 0
                   skipped = 0
                   rows.each do |r|
                     name = r['name'].to_s.strip
                     if name.empty?
                       skipped += 1
                       next
                     end
                     entry = WkCrmEnumeration.find_or_initialize_by(:enum_type => 'CC', :name => name)
                     entry.active = r['status'].to_s.strip.downcase != 'inactive'
                     entry.save ? created += 1 : skipped += 1
                   end
                   result(created, skipped)
                 }),
      Import.new(slug: 'skills', title: 'Skills', category: 'Organization',
                 columns: [['name', true, 'Ruby'], ['status', false, 'active']],
                 note: 'Skill sets are CRM enumerations (type SS).',
                 importer: ->(rows) {
                   created = 0
                   skipped = 0
                   rows.each do |r|
                     name = r['name'].to_s.strip
                     if name.empty?
                       skipped += 1
                       next
                     end
                     entry = WkCrmEnumeration.find_or_initialize_by(:enum_type => 'SK', :name => name)
                     entry.active = r['status'].to_s.strip.downcase != 'inactive'
                     entry.save ? created += 1 : skipped += 1
                   end
                   result(created, skipped)
                 }),
      Import.new(slug: 'work_calendars', title: 'Work calendars', category: 'Leave',
                 columns: [['name', true, 'Berlin office'], ['working_days', true, '1111100'],
                           ['hours_per_day', false, '8'], ['status', false, 'active']],
                 importer: ->(rows) {
                   created = 0
                   skipped = 0
                   rows.each do |r|
                     name = r['name'].to_s.strip
                     if name.empty?
                       skipped += 1
                       next
                     end
                     day_map = r['working_days'].to_s.strip
                     days = []
                     day_map.each_char.with_index { |ch, idx| days << (idx + 1) if ch == '1' }
                     cal = WkLeaveCalendar.find_or_initialize_by(:name => name)
                     cal.hours_per_day = r['hours_per_day'].presence || 8.0
                     cal.working_days = days.empty? ? '1,2,3,4,5' : days.join(',')
                     cal.active = r['status'].to_s.strip.downcase != 'inactive'
                     cal.save ? created += 1 : skipped += 1
                   end
                   result(created, skipped)
                 }),
      Import.new(slug: 'employees', title: 'Import employees', category: 'Employees and groups',
                 columns: [['employee_number', true, 'E00012'], ['first_name', true, 'Ana'], ['last_name', true, 'Garcia'],
                           ['work_email', true, 'ana@example.com'], ['login', false, 'ana'], ['department', false, ''],
                           ['position', false, ''], ['location', false, ''], ['manager_employee_number', false, ''],
                           ['job_grade', false, ''], ['cost_center', false, ''], ['employment_type', false, ''],
                           ['hire_date', false, '2026-01-05'], ['fte', false, '1.0']],
                 note: 'Department, position, job grade and cost center are matched by enumeration name; the location ' \
                       'is matched by location name; the manager is matched by employee number.',
                 importer: ->(rows) {
                   created = 0
                   skipped = 0
                   errors = []
                   rows.each do |r|
                     number = r['employee_number'].to_s.strip
                     if number.empty? || r['first_name'].blank? || r['last_name'].blank?
                       skipped += 1
                       next
                     end
                     if WkUser.find_by(:employee_id => number).present?
                       skipped += 1
                       next
                     end
                     login = r['login'].to_s.strip
                     login = "#{r['first_name'].to_s.strip.downcase}.#{r['last_name'].to_s.strip.downcase}#{created + 1}" if login.empty?
                     mail = r['work_email'].to_s.strip
                     if mail.empty?
                       skipped += 1
                       next
                     end
                     user = User.new
                     user.login = login
                     user.firstname = r['first_name'].to_s.strip
                     user.lastname = r['last_name'].to_s.strip
                     user.mail = mail
                     user.status = User::STATUS_ACTIVE
                     user.language = Setting.default_language
                     if user.save(:validate => false)
                       wk = WkUser.find_or_initialize_by(:user_id => user.id)
                       wk.employee_id = number
                       wk.join_date = parse_date(r['hire_date'])
                       wk.fte = r['fte'].presence || 1.0
                       wk.employment_type = r['employment_type'].presence
                       wk.department_id = dept_id(r['department']) if r['department'].present?
                       wk.position_id = enum_by_code('PS', r['position'])&.id if r['position'].present?
                       wk.job_grade_id = enum_by_code('JG', r['job_grade'])&.id if r['job_grade'].present?
                       wk.cost_center_id = enum_by_code('CC', r['cost_center'])&.id if r['cost_center'].present?
                       if r['location'].present?
                         loc = WkLocation.find_by(:name => r['location'].to_s.strip)
                         wk.location_id = loc.id if loc
                       end
                       wk.save
                       if r['manager_employee_number'].present?
                         manager = user_by_number(r['manager_employee_number'])
                         user.update_column(:parent_id, manager.id) if manager.present?
                       end
                       created += 1
                     else
                       skipped += 1
                       errors << "Row #{number}: #{user.errors.full_messages.join(', ')}"
                     end
                   end
                   result(created, skipped, errors)
                 }),
      Import.new(slug: 'employee_updates', title: 'Employee profile updates', category: 'Employees and groups',
                 columns: [['employee_number', true, 'E00012'], ['first_name', false, ''], ['last_name', false, ''],
                           ['work_email', false, ''], ['hire_date', false, ''], ['probation_end_date', false, ''],
                           ['contract_end_date', false, ''], ['personal_email', false, ''], ['personal_phone', false, ''],
                           ['emergency_contact', false, ''], ['department', false, '']],
                 note: 'Personal e-mail and personal phone are stored in the employee address record.',
                 importer: ->(rows) {
                   created = 0
                   skipped = 0
                   errors = []
                   rows.each do |r|
                     user = user_by_number(r['employee_number'])
                     if user.nil?
                       skipped += 1
                       errors << "Row #{r['employee_number']}: employee not found"
                       next
                     end
                     changed = false
                     if r['first_name'].present?
                       user.firstname = r['first_name'].strip
                       changed = true
                     end
                     if r['last_name'].present?
                       user.lastname = r['last_name'].strip
                       changed = true
                     end
                     if r['work_email'].present?
                       user.mail = r['work_email'].strip
                       changed = true
                     end
                     if changed && user.save
                       created += 1
                     elsif changed
                       skipped += 1
                     end
                     wk = wk_user_for(user)
                     wk_saved = false
                     wk.join_date = parse_date(r['hire_date']) if r['hire_date'].present?
                     wk.probation_end_date = parse_date(r['probation_end_date']) if r['probation_end_date'].present?
                     wk.contract_end_date = parse_date(r['contract_end_date']) if r['contract_end_date'].present?
                     wk.emergency_contact = r['emergency_contact'].strip if r['emergency_contact'].present?
                     if r['department'].present?
                       dept = dept_enum(r['department'])
                       wk.department_id = dept.id if dept
                     end
                     if r['personal_email'].present? || r['personal_phone'].present?
                       addr = wk.address_id.present? ? (WkAddress.find_by(:id => wk.address_id) || WkAddress.new) : WkAddress.new
                       addr.email = r['personal_email'].strip if r['personal_email'].present?
                       addr.home_phone = r['personal_phone'].strip if r['personal_phone'].present?
                       if addr.save
                         wk.address_id = addr.id
                         wk_saved = true
                       end
                     end
                     if wk.changed?
                       wk.save
                       wk_saved = true
                     end
                     created += 1 if !changed && wk_saved
                   end
                   result(created, skipped, errors)
                 }),
      Import.new(slug: 'employment_changes', title: 'Employment changes', category: 'Employees and groups',
                 columns: [['employee_number', true, 'E00012'], ['effective_from', false, '2026-04-01'],
                           ['reason', false, 'transfer'], ['department', false, ''], ['position', false, ''],
                           ['location', false, ''], ['manager_employee_number', false, ''], ['job_grade', false, ''],
                           ['cost_center', false, ''], ['employment_type', false, ''], ['employment_status', false, ''],
                           ['fte', false, ''], ['note', false, '']],
                 note: 'The change is applied to the employee record, recorded in the employment change history (one row ' \
                       'per field whose value changed) and the note is appended to the employee notes field. ' \
                       'employment_status accepts active or locked.',
                 importer: ->(rows) {
                   created = 0
                   skipped = 0
                   errors = []
                   rows.each do |r|
                     user = user_by_number(r['employee_number'])
                     if user.nil?
                       skipped += 1
                       errors << "Row #{r['employee_number']}: employee not found"
                       next
                     end
                     wk = wk_user_for(user)
                     before_snapshot = employment_snapshot(wk, user)
                     touched = false
                     if r['department'].present?
                       dept = dept_enum(r['department'])
                       if dept
                         wk.department_id = dept.id
                         touched = true
                       end
                     end
                     if r['position'].present?
                       pos = enum_by_code('PS', r['position'])
                       if pos
                         wk.position_id = pos.id
                         touched = true
                       end
                     end
                     if r['job_grade'].present?
                       jg = enum_by_code('JG', r['job_grade'])
                       if jg
                         wk.job_grade_id = jg.id
                         touched = true
                       end
                     end
                     if r['cost_center'].present?
                       cc = enum_by_code('CC', r['cost_center'])
                       if cc
                         wk.cost_center_id = cc.id
                         touched = true
                       end
                     end
                     if r['location'].present?
                       loc = WkLocation.find_by(:name => r['location'].strip)
                       if loc
                         wk.location_id = loc.id
                         touched = true
                       end
                     end
                     if r['employment_type'].present?
                       wk.employment_type = r['employment_type'].strip
                       touched = true
                     end
                     if r['fte'].present?
                       wk.fte = r['fte']
                       touched = true
                     end
                     if r['note'].present?
                       wk.notes = [wk.notes.presence, r['note'].to_s.strip].compact.join("\n")
                       touched = true
                     end
                     if r['manager_employee_number'].present?
                       manager = user_by_number(r['manager_employee_number'])
                       if manager
                         user.update_column(:parent_id, manager.id)
                         touched = true
                       end
                     end
                     if r['employment_status'].present?
                       new_status = r['employment_status'].to_s.strip.downcase == 'active' ? User::STATUS_ACTIVE : User::STATUS_LOCKED
                       if user.status != new_status
                         user.update_column(:status, new_status)
                         touched = true
                       end
                     end
                     if touched && wk.save
                       wk.update_columns(:updated_at => Time.current)
                       after_snapshot = employment_snapshot(wk, user.reload)
                       WkEmploymentChange.record(user.id, parse_date(r['effective_from']) || Date.current,
                                                 r['reason'], r['note'], before_snapshot, after_snapshot,
                                                 User.current.id)
                       created += 1
                     else
                       skipped += 1
                     end
                   end
                   result(created, skipped, errors)
                 }),
      Import.new(slug: 'terminations', title: 'Terminations', category: 'Employees and groups',
                 columns: [['employee_number', true, 'E00012'], ['termination_date', true, '2026-06-30'],
                           ['termination_reason', true, 'Resignation'], ['note', false, '']],
                 importer: ->(rows) {
                   created = 0
                   skipped = 0
                   errors = []
                   rows.each do |r|
                     user = user_by_number(r['employee_number'])
                     date = parse_date(r['termination_date'])
                     if user.nil? || date.nil?
                       skipped += 1
                       errors << "Row #{r['employee_number']}: employee not found or date invalid"
                       next
                     end
                     wk = wk_user_for(user)
                     wk.termination_date = date
                     wk.notes = "Termination reason: #{r['termination_reason']} #{r['note']}".strip
                     wk.save ? created += 1 : skipped += 1
                   end
                   result(created, skipped, errors)
                 }),
      Import.new(slug: 'employee_groups', title: 'HR groups', category: 'Employees and groups',
                 columns: [['name', true, 'Engineering']],
                 note: 'HR groups are Redmine groups; the group name is stored in the group lastname field, which ' \
                       'leaves no room for a separate code or description.',
                 importer: ->(rows) {
                   created = 0
                   skipped = 0
                   rows.each do |r|
                     name = r['name'].to_s.strip
                     if name.empty?
                       skipped += 1
                       next
                     end
                     group = Group.find_or_initialize_by(:lastname => name)
                     group.save ? created += 1 : skipped += 1
                   end
                   result(created, skipped)
                 }),
      Import.new(slug: 'employee_group_members', title: 'HR group members', category: 'Employees and groups',
                 columns: [['group', true, 'Engineering'], ['employee_number', true, 'E00012']],
                 note: 'Group membership is the Redmine groups_users join table, which has no effective date columns.',
                 importer: ->(rows) {
                   created = 0
                   skipped = 0
                   rows.each do |r|
                     group = Group.find_by(:lastname => r['group'].to_s.strip)
                     user = user_by_number(r['employee_number'])
                     if group.nil? || user.nil?
                       skipped += 1
                       next
                     end
                     if group.users.exists?(user.id)
                       skipped += 1
                       next
                     end
                     group.users << user
                     created += 1
                   end
                   result(created, skipped)
                 }),
      Import.new(slug: 'employee_skills', title: 'Employee skills', category: 'Employees and groups',
                 columns: [['employee_number', true, 'E00012'], ['skill', true, 'Ruby'], ['proficiency', false, '3'],
                           ['experience', false, '0']],
                 note: 'The skill must exist as a skill set (CRM enumeration of type SK); a missing experience ' \
                       'column falls back to 0, which the skill record requires.',
                 importer: ->(rows) {
                   created = 0
                   skipped = 0
                   rows.each do |r|
                     user = user_by_number(r['employee_number'])
                     skill_set = WkCrmEnumeration.find_by(:enum_type => 'SK', :name => r['skill'].to_s.strip)
                     if user.nil? || skill_set.nil?
                       skipped += 1
                       next
                     end
                     skill = WkSkill.find_or_initialize_by(:user_id => user.id, :skill_set_id => skill_set.id)
                     skill.rating = r['proficiency'].presence || 3
                     skill.experience = r['experience'].presence || 0
                     skill.save ? created += 1 : skipped += 1
                   end
                   result(created, skipped)
                 }),
      Import.new(slug: 'employee_logins', title: 'Redmine login links', category: 'Employees and groups',
                 columns: [['employee_number', true, 'E00012'], ['login', true, 'ana']],
                 importer: ->(rows) {
                   created = 0
                   skipped = 0
                   errors = []
                   rows.each do |r|
                     user = user_by_number(r['employee_number'])
                     if user.nil?
                       skipped += 1
                       errors << "Row #{r['employee_number']}: employee not found"
                       next
                     end
                     user.login = r['login'].to_s.strip
                     if user.save
                       created += 1
                     else
                       skipped += 1
                       errors << "Row #{r['employee_number']}: #{user.errors.full_messages.join(', ')}"
                     end
                   end
                   result(created, skipped, errors)
                 }),
      Import.new(slug: 'leave_types', title: 'Leave types', category: 'Leave',
                 columns: [['code', true, 'ANNUAL'], ['name', true, 'Annual leave'], ['color', false, 'blue'],
                           ['is_paid', false, 'true'], ['tracks_balance', false, 'true'], ['allow_half_day', false, 'false'],
                           ['sensitive', false, 'false'], ['requires_reason', false, 'false'],
                           ['count_non_working_days', false, 'false'], ['allow_self_cancel_approved', false, 'false'],
                           ['min_notice_days', false, '0'], ['max_consecutive_days', false, ''],
                           ['sort_order', false, '0'], ['status', false, 'active']],
                 note: 'A leave type is a Redmine issue. When no issue with that name exists, the import creates one ' \
                       'in the project and tracker of the most recent existing leave-type issue, or in the first ' \
                       'project with its default tracker, and registers it in leave_settings.',
                 importer: ->(rows) {
                   created = 0
                   skipped = 0
                   errors = []
                   rows.each do |r|
                     issue = Issue.find_by(:subject => r['name'].to_s.strip)
                     if issue.nil?
                       issue = create_leave_type_issue(r['name'].to_s.strip, errors)
                       if issue.nil?
                         skipped += 1
                         next
                       end
                     end
                     setting = WkLeaveTypeSetting.find_or_initialize_by(:issue_id => issue.id)
                     setting.code = r['code'].to_s.strip
                     setting.color = r['color'].presence
                     setting.min_notice_days = r['min_notice_days'].to_i
                     setting.max_consecutive_days = r['max_consecutive_days'].presence
                     setting.sort_order = r['sort_order'].to_i
                     setting.status = r['status'].presence || 'active'
                     setting.is_paid = parse_bool(r['is_paid'])
                     setting.tracks_balance = parse_bool(r['tracks_balance'])
                     setting.allow_half_day = parse_bool(r['allow_half_day'])
                     setting.sensitive = parse_bool(r['sensitive'])
                     setting.requires_reason = parse_bool(r['requires_reason'])
                     setting.count_non_working_days = parse_bool(r['count_non_working_days'])
                     setting.allow_self_cancel_approved = parse_bool(r['allow_self_cancel_approved'])
                     setting.save ? created += 1 : skipped += 1
                   end
                   result(created, skipped, errors)
                 }),
      Import.new(slug: 'leave_policies', title: 'Leave policies', category: 'Leave',
                 columns: [['leave_type_code', true, 'ANNUAL'], ['name', true, 'Annual - standard'],
                           ['effective_from', true, '2026-01-01'], ['effective_to', false, ''],
                           ['entitlement_days', true, '25'], ['accrual_method', false, 'annual'],
                           ['proration', false, 'none'], ['year_start_month', false, '1'], ['priority', false, '0'],
                           ['carry_forward_max', false, '5'], ['carry_forward_expiry_months', false, '3'],
                           ['max_balance', false, '30'], ['allow_negative', false, 'false'], ['negative_limit', false, '0']],
                 importer: ->(rows) {
                   created = 0
                   skipped = 0
                   rows.each do |r|
                     issue = issue_by_leave_code(r['leave_type_code'])
                     if issue.nil? || r['name'].blank?
                       skipped += 1
                       next
                     end
                     policy = WkLeavePolicy.find_or_initialize_by(:name => r['name'].to_s.strip)
                     policy.leave_type_id = issue.id
                     policy.effective_from = parse_date(r['effective_from'])
                     policy.effective_to = parse_date(r['effective_to'])
                     policy.entitlement_days = r['entitlement_days'].presence
                     policy.accrual_method = r['accrual_method'].presence || 'annual'
                     policy.proration = r['proration'].presence || 'none'
                     policy.year_start_month = r['year_start_month'].presence || 1
                     policy.priority = r['priority'].to_i
                     policy.carry_forward_max = r['carry_forward_max'].presence
                     policy.carry_forward_expiry_months = r['carry_forward_expiry_months'].presence
                     policy.max_balance = r['max_balance'].presence
                     policy.allow_negative = parse_bool(r['allow_negative'])
                     policy.negative_limit = r['negative_limit'].presence
                     policy.save ? created += 1 : skipped += 1
                   end
                   result(created, skipped)
                 }),
      Import.new(slug: 'leave_opening_balances', title: 'Opening leave balances', category: 'Leave',
                 columns: [['employee_number', true, 'E00012'], ['leave_type_code', true, 'ANNUAL'],
                           ['as_of', true, '2026-01-01'], ['days', true, '12'], ['note', false, '']],
                 importer: ->(rows) {
                   created = 0
                   skipped = 0
                   errors = []
                   rows.each do |r|
                     user = user_by_number(r['employee_number'])
                     issue = issue_by_leave_code(r['leave_type_code'])
                     date = parse_date(r['as_of'])
                     if user.nil? || issue.nil? || date.nil?
                       skipped += 1
                       errors << "Row #{r['employee_number']}: employee, leave type or date not resolved"
                       next
                     end
                     exists = WkLeaveLedgerEntry.exists?(:user_id => user.id, :leave_type_id => issue.id, :entry_date => date, :entry_type => 'opening')
                     if exists
                       skipped += 1
                       next
                     end
                     entry = WkLeaveLedgerEntry.new(:user_id => user.id, :leave_type_id => issue.id, :entry_date => date,
                                                    :entry_type => 'opening', :days => r['days'].to_f,
                                                    :note => r['note'].presence || 'Opening balance',
                                                    :created_by_user_id => User.current.id)
                     if entry.save
                       balance = WkUserLeave.find_or_initialize_by(:user_id => user.id, :issue_id => issue.id, :accrual_on => date)
                       balance.balance = r['days'].to_f
                       balance.accrual = 0
                       balance.used = 0
                       balance.save
                       created += 1
                     else
                       skipped += 1
                     end
                   end
                   result(created, skipped, errors)
                 }),
      Import.new(slug: 'leave_history', title: 'Past leave (before go-live)', category: 'Leave',
                 columns: [['employee_number', true, 'E00012'], ['leave_type_code', true, 'ANNUAL'],
                           ['start_on', true, '2025-07-01'], ['end_on', false, '2025-07-05'],
                           ['start_portion', false, 'full'], ['end_portion', false, 'full'], ['reason', false, '']],
                 note: 'A leave record stores one half-day flag only, so start_portion or end_portion set to half marks ' \
                       'the record as a half day.',
                 importer: ->(rows) {
                   created = 0
                   skipped = 0
                   errors = []
                   rows.each do |r|
                     user = user_by_number(r['employee_number'])
                     issue = issue_by_leave_code(r['leave_type_code'])
                     start_on = parse_date(r['start_on'])
                     if user.nil? || issue.nil? || start_on.nil?
                       skipped += 1
                       errors << "Row #{r['employee_number']}: employee, leave type or start date not resolved"
                       next
                     end
                     end_on = parse_date(r['end_on']) || start_on
                     half = ['half', 'half_day', 'half-day'].include?(r['start_portion'].to_s.strip.downcase) ||
                            ['half', 'half_day', 'half-day'].include?(r['end_portion'].to_s.strip.downcase)
                     req = WkLeaveReq.new(:user_id => user.id, :leave_type_id => issue.id,
                                          :start_date => start_on, :end_date => end_on, :leave_reasons => r['reason'],
                                          :half_day => half)
                     if req.save
                       req.wkstatus.create!(:status_for_type => 'WkLeaveReq', :status => 'A',
                                            :status_date => Time.current, :status_by_id => User.current.id)
                       created += 1
                     else
                       skipped += 1
                       errors << "Row #{r['employee_number']}: #{req.errors.full_messages.join(', ')}"
                     end
                   end
                   result(created, skipped, errors)
                 }),
      Import.new(slug: 'holiday_calendars', title: 'Holiday calendars', category: 'Holidays',
                 columns: [['name', true, 'Germany 2026'], ['year', true, '2026'], ['locations', false, 'Berlin'],
                           ['active', false, 'true']],
                 note: 'A calendar stores the names of the locations it applies to, comma separated, and maps them to ' \
                       'the location ids it keeps.',
                 importer: ->(rows) {
                   created = 0
                   skipped = 0
                   errors = []
                   rows.each do |r|
                     name = r['name'].to_s.strip
                     if name.empty?
                       skipped += 1
                       next
                     end
                     cal = WkHolidayCalendar.find_or_initialize_by(:name => name)
                     cal.year = r['year'].presence || Date.current.year
                     cal.active = r['active'].blank? ? true : parse_bool(r['active'])
                     if r['locations'].present?
                       names = r['locations'].to_s.split(',', -1).map(&:strip).reject(&:empty?)
                       ids = []
                       names.each do |loc_name|
                         loc = WkLocation.find_by(:name => loc_name)
                         if loc
                           ids << loc.id
                         else
                           errors << "Row #{name}: location #{loc_name} not found"
                         end
                       end
                       cal.location_ids = ids.uniq.join(',')
                     end
                     cal.save ? created += 1 : skipped += 1
                   end
                   result(created, skipped, errors)
                 }),
      Import.new(slug: 'holiday_categories', title: 'Holiday categories', category: 'Holidays',
                 columns: [['code', true, 'NAT'], ['name', true, 'National holiday'], ['active', false, 'true']],
                 importer: ->(rows) {
                   created = 0
                   skipped = 0
                   rows.each do |r|
                     name = r['name'].to_s.strip
                     if name.empty?
                       skipped += 1
                       next
                     end
                     cat = WkHolidayCategory.find_or_initialize_by(:name => name)
                     cat.code = r['code'].to_s.strip
                     cat.active = r['active'].blank? ? true : parse_bool(r['active'])
                     cat.save ? created += 1 : skipped += 1
                   end
                   result(created, skipped)
                 }),
      Import.new(slug: 'holidays', title: 'Holidays', category: 'Holidays',
                 columns: [['date', true, '2026-12-25'], ['name', true, 'Christmas Day'], ['location', false, '']],
                 importer: ->(rows) {
                   created = 0
                   skipped = 0
                   rows.each do |r|
                     date = parse_date(r['date'])
                     if date.nil? || r['name'].blank?
                       skipped += 1
                       next
                     end
                     loc = r['location'].present? ? WkLocation.find_by(:name => r['location'].to_s.strip) : nil
                     existing = WkPublicHoliday.find_by(:holiday_date => date, :description => r['name'].to_s.strip)
                     if existing
                       skipped += 1
                       next
                     end
                     holiday = WkPublicHoliday.new(:holiday_date => date, :description => r['name'].to_s.strip,
                                                   :location_id => loc&.id, :created_by_user_id => User.current.id)
                     holiday.save ? created += 1 : skipped += 1
                   end
                   result(created, skipped)
                 }),
      Import.new(slug: 'onboarding_templates', title: 'Checklist templates', category: 'Onboarding',
                 columns: [['template_name', true, 'Standard onboarding'], ['item_title', true, 'Sign contract'],
                           ['item_kind', false, 'task'], ['template_description', false, '']],
                 note: 'A checklist template stores its items as "Name|Kind" lines. Department, location and ' \
                       'employment-type filters, assignee rules and due offsets are not part of wk_onboarding_templates.',
                 importer: ->(rows) {
                   created = 0
                   skipped = 0
                   grouped = rows.group_by { |r| r['template_name'].to_s.strip }
                   grouped.each do |name, list|
                     if name.empty?
                       skipped += list.size
                       next
                     end
                     template = WkOnboardingTemplate.find_or_initialize_by(:name => name)
                     template.description = list.first['template_description'].to_s
                     template.active = true
                     lines = list.map { |r| "#{r['item_title']}|#{r['item_kind'].presence || 'task'}" }.reject { |l| l.start_with?('|') }
                     template.tasks = lines.join("\n")
                     template.save ? created += 1 : skipped += list.size
                   end
                   result(created, skipped)
                 }),
      Import.new(slug: 'recruitment_candidates', title: 'Candidates', category: 'Recruitment',
                 columns: [['first_name', true, 'Ana'], ['last_name', true, 'Garcia'], ['email', false, ''],
                           ['phone', false, ''], ['source', true, 'website'], ['consent_on', false, ''],
                           ['notes', false, ''], ['requisition_reference', false, '']],
                 importer: ->(rows) {
                   created = 0
                   skipped = 0
                   rows.each do |r|
                     if r['first_name'].blank? || r['last_name'].blank?
                       skipped += 1
                       next
                     end
                     cand = WkRecruitmentCandidate.find_or_initialize_by(:email => r['email'].to_s.strip.presence,
                                                                         :first_name => r['first_name'].to_s.strip,
                                                                         :last_name => r['last_name'].to_s.strip)
                     cand.phone = r['phone'].presence
                     cand.source = r['source'].presence
                     cand.consent_on = parse_date(r['consent_on'])
                     cand.notes = r['notes'].presence
                     next unless cand.save
                     created += 1
                     if r['requisition_reference'].present?
                       req = WkRecruitmentRequisition.find_by(:reference => r['requisition_reference'].to_s.strip) ||
                             WkRecruitmentRequisition.find_by(:title => r['requisition_reference'].to_s.strip)
                       if req.present?
                         app = WkRecruitmentApplication.find_or_initialize_by(:requisition_id => req.id, :candidate_id => cand.id)
                         next unless app.new_record?
                         app.status = 'active'
                         app.applied_on = Date.current
                         app.save
                       end
                     end
                   end
                   result(created, skipped)
                 }),
      Import.new(slug: 'performance_goals', title: 'Goals', category: 'Performance',
                 columns: [['employee_number', true, 'E00012'], ['title', true, 'Ship v2'], ['description', false, ''],
                           ['goal_scope', false, 'employee'], ['period_start', false, ''], ['period_end', false, ''],
                           ['target', false, ''], ['progress_percent', false, '0'], ['status', false, 'active'],
                           ['parent_goal_title', false, ''], ['measurement_method', false, ''],
                           ['target_value', false, ''], ['actual_value', false, ''], ['unit', false, ''],
                           ['weightage', false, ''], ['department', false, '']],
                 importer: ->(rows) {
                   created = 0
                   skipped = 0
                   errors = []
                   rows.each do |r|
                     user = user_by_number(r['employee_number'])
                     if user.nil? || r['title'].blank?
                       skipped += 1
                       errors << "Row #{r['employee_number']}: employee not found or title missing"
                       next
                     end
                     goal = WkPerformanceGoal.new
                     goal.employee_id = user.id
                     goal.title = r['title'].to_s.strip
                     goal.description = r['description'].presence
                     goal.goal_scope = r['goal_scope'].presence || 'employee'
                     goal.period_start = parse_date(r['period_start'])
                     goal.period_end = parse_date(r['period_end'])
                     goal.target = r['target'].presence
                     goal.progress = r['progress_percent'].to_i
                     goal.status = r['status'].presence || 'active'
                     goal.measurement_method = r['measurement_method'].presence
                     goal.target_value = r['target_value'].presence
                     goal.actual_value = r['actual_value'].presence
                     goal.unit = r['unit'].presence
                     goal.weightage = r['weightage'].presence
                     if r['department'].present?
                       dept = enum_by_code('DP', r['department'])
                       goal.department_id = dept.id if dept
                     end
                     if r['parent_goal_title'].present?
                       parent = WkPerformanceGoal.find_by(:employee_id => user.id, :title => r['parent_goal_title'].to_s.strip)
                       goal.parent_goal_id = parent.id if parent
                     end
                     goal.save ? created += 1 : skipped += 1
                   end
                   result(created, skipped, errors)
                 }),
      Import.new(slug: 'training_courses', title: 'Training courses', category: 'Training',
                 columns: [['title', true, 'Security basics'], ['description', false, ''],
                           ['category', false, ''], ['duration_hours', false, '2'], ['status', false, 'active']],
                 note: 'Training courses keyed by title; the training table has no code field.',
                 importer: ->(rows) {
                   created = 0
                   skipped = 0
                   rows.each do |r|
                     name = r['title'].to_s.strip
                     if name.empty?
                       skipped += 1
                       next
                     end
                     course = WkTraining.find_or_initialize_by(:name => name)
                     course.description = r['description'].presence
                     course.category = r['category'].presence
                     course.duration_hours = r['duration_hours'].presence
                     course.active = r['status'].to_s.strip.downcase != 'inactive'
                     course.save ? created += 1 : skipped += 1
                   end
                   result(created, skipped)
                 }),
      Import.new(slug: 'training_sessions', title: 'Training sessions', category: 'Training',
                 columns: [['course', true, 'Security basics'], ['starts_at', true, '2026-05-01 09:00'],
                           ['ends_at', true, '2026-05-01 11:00'], ['location', false, ''], ['capacity', false, '10']],
                 note: 'The course is matched by training title.',
                 importer: ->(rows) {
                   created = 0
                   skipped = 0
                   rows.each do |r|
                     course = WkTraining.find_by(:name => r['course'].to_s.strip)
                     starts_at = (Time.zone.parse(r['starts_at'].to_s) rescue nil)
                     if course.nil? || starts_at.nil?
                       skipped += 1
                       next
                     end
                     session_row = WkTrainingSession.new
                     session_row.training_id = course.id
                     session_row.starts_at = starts_at
                     session_row.ends_at = (Time.zone.parse(r['ends_at'].to_s) rescue nil)
                     session_row.location = r['location'].presence
                     session_row.capacity = r['capacity'].presence
                     session_row.status = 'scheduled'
                     session_row.save ? created += 1 : skipped += 1
                   end
                   result(created, skipped)
                 }),
      Import.new(slug: 'training_completions', title: 'Completed training', category: 'Training',
                 columns: [['employee_number', true, 'E00012'], ['course', true, 'Security basics'],
                           ['completed_on', true, '2026-03-01'], ['expires_on', false, ''], ['score', false, ''],
                           ['notes', false, '']],
                 note: 'A completion is the training assignment of an employee; a pass flag and a provider are not ' \
                       'stored on that record.',
                 importer: ->(rows) {
                   created = 0
                   skipped = 0
                   rows.each do |r|
                     user = user_by_number(r['employee_number'])
                     course = WkTraining.find_by(:name => r['course'].to_s.strip)
                     completed_on = parse_date(r['completed_on'])
                     if user.nil? || course.nil? || completed_on.nil?
                       skipped += 1
                       next
                     end
                     assignment = WkTrainingAssignment.find_or_initialize_by(:training_id => course.id, :user_id => user.id)
                     assignment.status = 'completed'
                     assignment.completed_on = completed_on
                     assignment.expiry_date = parse_date(r['expires_on'])
                     assignment.score = r['score'].presence
                     assignment.remarks = r['notes'].presence
                     assignment.assigned_on ||= completed_on
                     assignment.save ? created += 1 : skipped += 1
                   end
                   result(created, skipped)
                 }),
      Import.new(slug: 'payroll_identifiers', title: 'Payroll IDs', category: 'Payroll',
                 columns: [['employee_number', true, 'E00012'], ['kind', true, 'tax_id'], ['value', true, '123456789']],
                 importer: ->(rows) {
                   created = 0
                   skipped = 0
                   rows.each do |r|
                     user = user_by_number(r['employee_number'])
                     if user.nil? || r['kind'].blank? || r['value'].blank?
                       skipped += 1
                       next
                     end
                     entry = WkPayrollIdentifier.find_or_initialize_by(:user_id => user.id, :kind => r['kind'].to_s.strip)
                     entry.value = r['value'].to_s.strip
                     entry.save ? created += 1 : skipped += 1
                   end
                   result(created, skipped)
                 }),
      Import.new(slug: 'expense_categories', title: 'Expense categories', category: 'Expenses',
                 columns: [['code', true, 'TRAV'], ['name', true, 'Travel'], ['kind', false, 'expense'],
                           ['gl_code', false, ''], ['description', false, '']],
                 note: 'A receipt threshold cannot be imported: expense entries carry no category, so nothing could ' \
                       'enforce it.',
                 importer: ->(rows) {
                   created = 0
                   skipped = 0
                   rows.each do |r|
                     name = r['name'].to_s.strip
                     if name.empty?
                       skipped += 1
                       next
                     end
                     cat = WkExpenseCategory.find_or_initialize_by(:name => name)
                     cat.code = r['code'].to_s.strip
                     cat.kind = r['kind'].presence || 'expense'
                     cat.gl_code = r['gl_code'].presence
                     cat.description = r['description'].presence
                     cat.status = 'active'
                     cat.save ? created += 1 : skipped += 1
                   end
                   result(created, skipped)
                 }),
      Import.new(slug: 'exchange_rates', title: 'Exchange rates', category: 'Expenses',
                 columns: [['from_currency', true, 'USD'], ['to_currency', true, 'EUR'], ['rate', true, '0.92'],
                           ['effective_on', false, '2026-01-01'], ['source', false, 'manual']],
                 note: 'A rate is written to the exchange rate table and to the rate history, where the effective date ' \
                       'and the source are stored.',
                 importer: ->(rows) {
                   created = 0
                   skipped = 0
                   rows.each do |r|
                     from_c = r['from_currency'].to_s.strip
                     to_c = r['to_currency'].to_s.strip
                     if from_c.empty? || to_c.empty? || r['rate'].blank?
                       skipped += 1
                       next
                     end
                     rate = WkExCurrencyRate.find_or_initialize_by(:from_c => from_c, :to_c => to_c)
                     rate.ex_rate = r['rate'].to_f
                     rate.is_manual = r['source'].blank? || r['source'].to_s.strip.downcase == 'manual'
                     if rate.save
                       WkExchangeRateHistory.create(:from_c => from_c, :to_c => to_c, :ex_rate => r['rate'].to_f,
                                                    :rate_date => (parse_date(r['effective_on']) || Date.current),
                                                    :provider => r['source'].presence,
                                                    :is_manual => rate.is_manual)
                       created += 1
                     else
                       skipped += 1
                     end
                   end
                   result(created, skipped)
                 }),
      Import.new(slug: 'attendance', title: 'Attendance records', category: 'Attendance',
                 columns: [['employee_number', true, 'E00012'], ['date', true, '2026-03-02'],
                           ['clock_in', true, '09:00'], ['clock_out', true, '18:00']],
                 importer: ->(rows) {
                   created = 0
                   skipped = 0
                   rows.each do |r|
                     user = user_by_number(r['employee_number'])
                     date = parse_date(r['date'])
                     if user.nil? || date.nil?
                       skipped += 1
                       next
                     end
                     start_at = Time.zone.parse("#{date} #{r['clock_in']}") rescue nil
                     end_at = Time.zone.parse("#{date} #{r['clock_out']}") rescue nil
                     if start_at.nil? || end_at.nil?
                       skipped += 1
                       next
                     end
                     record = WkAttendance.new(:user_id => user.id, :start_time => start_at, :end_time => end_at,
                                               :hours => ((end_at - start_at) / 3600.0).round(2))
                     record.save ? created += 1 : skipped += 1
                   end
                   result(created, skipped)
                 }),
      Import.new(slug: 'employee_qualifications', title: 'Employee qualifications', category: 'Employees and groups',
                 columns: [['employee_number', true, 'E00012'], ['title', true, 'AWS certification'],
                           ['kind', false, 'certification'], ['issuer', false, 'Amazon'],
                           ['awarded_on', false, '2025-06-01'], ['expires_on', false, '2028-06-01'],
                           ['registration_number', false, ''], ['notes', false, '']],
                 note: 'A qualification is matched by employee and title, so a re-import updates the existing row.',
                 importer: ->(rows) {
                   created = 0
                   skipped = 0
                   errors = []
                   rows.each do |r|
                     user = user_by_number(r['employee_number'])
                     title = r['title'].to_s.strip
                     if user.nil? || title.empty?
                       skipped += 1
                       errors << "Row #{r['employee_number']}: employee not found or title missing"
                       next
                     end
                     qual = WkEmployeeQualification.find_or_initialize_by(:user_id => user.id, :name => title)
                     qual.kind = r['kind'].presence || 'certification'
                     qual.institution = r['issuer'].presence
                     qual.issued_on = parse_date(r['awarded_on'])
                     qual.expires_on = parse_date(r['expires_on'])
                     qual.registration_number = r['registration_number'].presence
                     qual.notes = r['notes'].presence
                     qual.created_by_user_id ||= User.current.id
                     qual.save ? created += 1 : skipped += 1
                   end
                   result(created, skipped, errors)
                 }),
      Import.new(slug: 'employee_work_calendars', title: 'Employee working weeks', category: 'Leave',
                 columns: [['employee_number', true, 'E00012'], ['work_calendar', true, 'Standard week'],
                           ['effective_from', true, '2026-01-01'], ['effective_to', false, '']],
                 note: 'The working week is matched by leave calendar name; it replaces the location calendar for that ' \
                       'employee from the effective date.',
                 importer: ->(rows) {
                   created = 0
                   skipped = 0
                   errors = []
                   rows.each do |r|
                     user = user_by_number(r['employee_number'])
                     calendar = WkLeaveCalendar.find_by(:name => r['work_calendar'].to_s.strip)
                     if user.nil? || calendar.nil?
                       skipped += 1
                       errors << "Row #{r['employee_number']}: employee or working calendar not found"
                       next
                     end
                     entry = WkEmployeeWorkCalendar.find_or_initialize_by(:user_id => user.id,
                                                                         :leave_calendar_id => calendar.id,
                                                                         :effective_from => parse_date(r['effective_from']))
                     entry.effective_to = parse_date(r['effective_to'])
                     entry.created_by_user_id ||= User.current.id
                     entry.save ? created += 1 : skipped += 1
                   end
                   result(created, skipped, errors)
                 }),
      Import.new(slug: 'holiday_assignments', title: 'Holiday calendar assignments', category: 'Holidays',
                 columns: [['calendar', true, 'Germany 2026'], ['target_kind', true, 'department'], ['target', false, 'Sales Europe'],
                           ['active', false, 'true']],
                 note: 'target_kind is global, department, location, employment_type or employee; target is the ' \
                       'department or location name, the employment type, or the employee number.',
                 importer: ->(rows) {
                   created = 0
                   skipped = 0
                   errors = []
                   rows.each do |r|
                     calendar = WkHolidayCalendar.find_by(:name => r['calendar'].to_s.strip)
                     kind = r['target_kind'].to_s.strip.downcase
                     kind = 'global' if kind.empty?
                     if calendar.nil? || !WkHolidayAssignment::TARGET_KINDS.include?(kind)
                       skipped += 1
                       errors << "Row #{r['calendar']}: calendar not found or unknown target kind #{r['target_kind']}"
                       next
                     end
                     target_id = nil
                     target_value = nil
                     if kind != 'global'
                       if kind == 'employment_type'
                         target_value = r['target'].to_s.strip
                       else
                         target_id = holiday_target_id(kind, r['target'])
                       end
                       if target_id.nil? && target_value.blank?
                         skipped += 1
                         errors << "Row #{r['calendar']}: target #{r['target']} not found for #{kind}"
                         next
                       end
                     end
                     assignment = WkHolidayAssignment.find_or_initialize_by(:holiday_calendar_id => calendar.id,
                                                                           :target_kind => kind, :target_id => target_id,
                                                                           :target_value => target_value)
                     assignment.active = r['active'].blank? ? true : parse_bool(r['active'])
                     assignment.created_by_user_id ||= User.current.id
                     assignment.save ? created += 1 : skipped += 1
                   end
                   result(created, skipped, errors)
                 }),
      Import.new(slug: 'holiday_overrides', title: 'Holiday exceptions for employees', category: 'Holidays',
                 columns: [['employee_number', true, 'E00012'], ['date', true, '2026-03-20'],
                           ['state', true, 'holiday'], ['note', false, '']],
                 note: 'state holiday adds the date to that employee holidays, workday removes it.',
                 importer: ->(rows) {
                   created = 0
                   skipped = 0
                   errors = []
                   rows.each do |r|
                     user = user_by_number(r['employee_number'])
                     date = parse_date(r['date'])
                     state = r['state'].to_s.strip.downcase
                     if user.nil? || date.nil? || !WkHolidayOverride::STATES.include?(state)
                       skipped += 1
                       errors << "Row #{r['employee_number']}: employee, date or state not resolved"
                       next
                     end
                     override = WkHolidayOverride.find_or_initialize_by(:user_id => user.id, :override_date => date)
                     override.state = state
                     override.note = r['note'].presence
                     override.created_by_user_id ||= User.current.id
                     override.save ? created += 1 : skipped += 1
                   end
                   result(created, skipped, errors)
                 }),
      Import.new(slug: 'training_requirements', title: 'Mandatory training rules', category: 'Training',
                 columns: [['name', true, 'Lab safety'], ['course', true, 'Security basics'],
                           ['target_kind', false, 'global'], ['target', false, ''],
                           ['employment_type', false, ''], ['due_kind', false, 'none'], ['due_days', false, ''],
                           ['due_on', false, ''], ['recurring', false, 'false'], ['active', false, 'true']],
                 note: 'target_kind is global, department, location, employment_type or employee; a rule makes its course ' \
                       'required for every matching employee in the compliance report.',
                 importer: ->(rows) {
                   created = 0
                   skipped = 0
                   errors = []
                   rows.each do |r|
                     name = r['name'].to_s.strip
                     course = WkTraining.find_by(:name => r['course'].to_s.strip)
                     kind = r['target_kind'].to_s.strip.downcase
                     kind = 'global' if kind.empty?
                     if name.empty? || course.nil? || !WkTrainingRequirementRule::TARGET_KINDS.include?(kind)
                       skipped += 1
                       errors << "Row #{r['name']}: name, course or target kind not resolved"
                       next
                     end
                     rule = WkTrainingRequirementRule.find_or_initialize_by(:name => name, :training_id => course.id)
                     rule.target_kind = kind
                     rule.employment_type = r['employment_type'].presence
                     rule.due_kind = WkTrainingRequirementRule::DUE_KINDS.include?(r['due_kind'].to_s.strip) ? r['due_kind'].to_s.strip : 'none'
                     rule.due_days = r['due_days'].presence
                     rule.due_on = parse_date(r['due_on'])
                     rule.recurring = parse_bool(r['recurring'])
                     rule.active = r['active'].blank? ? true : parse_bool(r['active'])
                     rule.created_by_user_id ||= User.current.id
                     if kind != 'global'
                       if kind == 'employment_type'
                         rule.target_value = r['target'].to_s.strip
                         if rule.target_value.blank?
                           skipped += 1
                           errors << "Row #{r['name']}: target employment type missing"
                           next
                         end
                       else
                         target_id = holiday_target_id(kind, r['target'])
                         if target_id.nil?
                           skipped += 1
                           errors << "Row #{r['name']}: target #{r['target']} not found for #{kind}"
                           next
                         end
                         rule.target_ids = target_id.to_s
                       end
                     end
                     rule.save ? created += 1 : skipped += 1
                   end
                   result(created, skipped, errors)
                 }),
      Import.new(slug: 'announcements', title: 'Announcements', category: 'Employees and groups',
                 columns: [['title', true, 'New travel policy'], ['body', true, 'Please read the new policy.'],
                           ['audience_kind', false, 'all'], ['department_codes', false, ''],
                           ['location_codes', false, ''], ['project_identifiers', false, ''],
                           ['team_manager_numbers', false, ''], ['group_codes', false, ''],
                           ['publish_at', false, '2026-11-01 08:00'], ['expires_at', false, ''],
                           ['requires_acknowledgement', false, 'yes']],
                 note: 'Announcements keyed by title; codes in the audience columns are separated by spaces.',
                 importer: ->(rows) {
                   created = 0
                   skipped = 0
                   errors = []
                   rows.each do |r|
                     title = r['title'].to_s.strip
                     if title.empty?
                       skipped += 1
                       next
                     end
                     announcement = WkAnnouncement.find_or_initialize_by(:title => title)
                     announcement.body = r['body']
                     kind = r['audience_kind'].to_s.strip.downcase
                     kind = 'all' unless WkAnnouncement::AUDIENCE_KINDS.include?(kind)
                     announcement.audience_kind = kind
                     publish_at = (Time.zone.parse(r['publish_at'].to_s) rescue nil)
                     expires_at = (Time.zone.parse(r['expires_at'].to_s) rescue nil)
                     announcement.publish_at = publish_at
                     announcement.expires_at = expires_at
                     announcement.requires_acknowledgement = parse_bool(r['requires_acknowledgement'])
                     announcement.status = publish_at.present? && publish_at > Time.current ? 'scheduled' : 'published'
                     announcement.created_by_user_id = User.current&.id if announcement.new_record?
                     unless announcement.save
                       skipped += 1
                       errors << "Row #{title}: #{announcement.errors.full_messages.join(', ')}"
                       next
                     end
                     created += 1
                     add_announcement_audiences(announcement, kind, r, errors) if kind != 'all'
                   end
                   result(created, skipped, errors)
                 })
    ]
  end
end
