# Seeds demo data for ERPmine so the HR and CRM pages are populated on a fresh install.
# Idempotent: safe to run multiple times.
#
#   bundle exec rake redmine:wktime:sample_data RAILS_ENV=production
#
require 'base64'

module WktimeSampleData
  POSITIONS = ['Software Engineer', 'Senior Engineer', 'Team Lead', 'QA Engineer', 'HR Executive'].freeze
  JOB_GRADES = ['G1 - Junior', 'G2 - Mid', 'G3 - Senior', 'G4 - Principal'].freeze
  COST_CENTERS = ['CC-100 Engineering', 'CC-200 Operations', 'CC-300 HR'].freeze
  DEPARTMENTS = ['Engineering', 'Operations', 'Human Resources'].freeze
  COURSES = [
    { name: 'Security Awareness', category: 'Compliance', mandatory: true, hours: 1.5,
      description: 'Annual security and phishing awareness training.' },
    { name: 'Data Privacy Essentials', category: 'Compliance', mandatory: true, hours: 1.0,
      description: 'Handling customer data responsibly.' },
    { name: 'Agile Fundamentals', category: 'Professional', mandatory: false, hours: 4.0,
      description: 'Scrum and Kanban basics.' },
    { name: 'Effective Communication', category: 'Soft Skills', mandatory: false, hours: 2.0,
      description: 'Written and verbal communication at work.' }
  ].freeze
  DEFAULT_ONBOARDING = [
    'Complete employee profile and bank details|HR',
    'IT equipment and email provisioning|IT',
    'Security and compliance orientation|Training',
    'Meet the team and assigned buddy|HR'
  ].freeze

  CRM_STAGES = ['Prospecting', 'Qualification', 'Proposal', 'Negotiation', 'Closed Won', 'Closed Lost'].freeze
  CRM_ACCOUNTS = [
    { name: 'Acme Industries', industry: 'Manufacturing', description: 'Industrial equipment maker (demo).' },
    { name: 'Globex Corporation', industry: 'Technology', description: 'Field service software vendor (demo).' },
    { name: 'Initech Systems', industry: 'Software', description: 'Enterprise software house (demo).' }
  ].freeze
  # A second account with the same name so the Duplicates page has a group to show.
  CRM_DUPLICATE_ACCOUNT = { name: 'Acme Industries', industry: 'Information Technology',
                            description: 'Demo duplicate of Acme Industries.' }.freeze
  CRM_CONTACTS = [
    { first_name: 'Asha', last_name: 'Rao', title: 'CTO', department: 'Engineering',
      account: 'Acme Industries', email: 'asha.rao@acme.example', phone: '555-0101' },
    { first_name: 'Ben', last_name: 'Carter', title: 'Operations Manager', department: 'Operations',
      account: 'Globex Corporation', email: 'ben.carter@globex.example', phone: '555-0102' },
    { first_name: 'Deepa', last_name: 'Menon', title: 'Procurement Lead', department: 'Purchasing',
      account: 'Initech Systems', email: 'deepa.menon@initech.example', phone: '555-0103' },
    { first_name: 'Evan', last_name: 'Novak', title: 'Plant Manager', department: 'Production',
      account: 'Acme Industries', email: 'evan.novak@acme.example', phone: '555-0104' }
  ].freeze
  CRM_LEADS = [
    { first_name: 'Farah', last_name: 'Khan', status: 'N', title: 'Head of IT', department: 'IT',
      email: 'farah.khan@newco.example', phone: '555-0110' },
    { first_name: 'Girish', last_name: 'Patel', status: 'A', title: 'Finance Director', department: 'Finance',
      email: 'girish.patel@zenith.example', phone: '555-0111' }
  ].freeze
  CRM_OPPORTUNITIES = [
    { name: 'Acme - plant monitoring rollout', account: 'Acme Industries', amount: 45000, probability: '60',
      close_in_days: 20, stage: 'Proposal' },
    { name: 'Globex - field service upgrade', account: 'Globex Corporation', amount: 18000, probability: '80',
      close_in_days: 10, stage: 'Negotiation' },
    { name: 'Initech - support renewal', account: 'Initech Systems', amount: 9000, probability: '30',
      close_in_days: 40, stage: 'Qualification' }
  ].freeze
  CRM_ACTIVITIES = [
    { name: 'Discovery call with Acme', contact: 'Asha Rao', activity_type: 'C', status: 'IP',
      start_in_days: -2, reminder_in_days: -1 },
    { name: 'Follow-up demo with Globex', contact: 'Ben Carter', activity_type: 'M', status: 'NS',
      start_in_days: 3, reminder_in_days: 2 }
  ].freeze
  CRM_NOTES = [
    { record: 'Asha Rao', note: 'Prefers on-site kickoff in the first week.', private: false },
    { record: 'Globex - field service upgrade', note: 'Decision maker asked for a 12 month discount.', private: true }
  ].freeze
  CRM_TAG_ASSIGNMENTS = {
    'vip' => ['Acme Industries', 'Asha Rao'],
    'renewal' => ['Initech - support renewal']
  }.freeze

  PUBLIC_HOLIDAYS = [
    { month: 1, day: 1, name: "New Year's Day", optional: false },
    { month: 5, day: 1, name: 'Labour Day', optional: false },
    { month: 12, day: 25, name: 'Christmas Day', optional: true }
  ].freeze
  HOLIDAY_GROUPS = [
    { name: 'Office staff', code: 'OFFICE', description: 'Standard office employees (demo).' },
    { name: 'Field staff', code: 'FIELD', description: 'Field and shift workers (demo).' }
  ].freeze
  HOLIDAY_CATEGORIES = [
    { name: 'Public holiday', code: 'PUBLIC' },
    { name: 'Company holiday', code: 'COMPANY' }
  ].freeze
  ANNOUNCEMENTS = [
    { title: 'Welcome to the ERPmine demo', body: 'This workspace is seeded with ERPmine demo data.',
      audience_kind: 'all', status: 'published', requires_acknowledgement: true },
    { title: 'Office closed for maintenance', body: 'The office will be closed on Saturday morning.',
      audience_kind: 'all', status: 'draft', requires_acknowledgement: false }
  ].freeze
  HR_DOCUMENT_CATEGORIES = [
    { name: 'Employment contract', code: 'CONTRACT', confidentiality: 'confidential' },
    { name: 'Identity proof', code: 'ID', confidentiality: 'restricted' },
    { name: 'Training certificate', code: 'TRAINING', confidentiality: 'normal' }
  ].freeze
  HR_DOCUMENTS = [
    { title: 'Employment contract', category: 'Employment contract', expires_in_days: nil,
      confidentiality: 'confidential', requires_acknowledgement: true },
    { title: 'Identity proof', category: 'Identity proof', expires_in_days: 20,
      confidentiality: 'restricted', requires_acknowledgement: false },
    { title: 'Security training certificate', category: 'Training certificate', expires_in_days: 200,
      confidentiality: 'normal', requires_acknowledgement: false }
  ].freeze
  RECRUITMENT_STAGES = [
    { name: 'Applied', code: 'APPLIED', kind: 'screening' },
    { name: 'Screening', code: 'SCREEN', kind: 'screening' },
    { name: 'Interview', code: 'INTERVIEW', kind: 'interview' },
    { name: 'Assessment', code: 'ASSESS', kind: 'assessment' },
    { name: 'Offer', code: 'OFFER', kind: 'offer' },
    { name: 'Hired', code: 'HIRED', kind: 'hired' },
    { name: 'Rejected', code: 'REJECTED', kind: 'rejected' }
  ].freeze
  RECRUITMENT_REQUISITION = {
    title: 'Senior Software Engineer', reference: 'REQ-DEMO-001', employment_type: 'full_time',
    headcount: 2, description: 'Demo requisition.', status: 'open'
  }.freeze
  RECRUITMENT_CANDIDATES = [
    { first_name: 'Priya', last_name: 'Nair', email: 'priya.nair@example.com', source: 'website',
      application_status: 'active', stage: 'Interview' },
    { first_name: 'Rahul', last_name: 'Verma', email: 'rahul.verma@example.com', source: 'referral',
      application_status: 'hired', stage: 'Hired' },
    { first_name: 'Neha', last_name: 'Iyer', email: 'neha.iyer@example.com', source: 'agency',
      application_status: 'active', stage: 'Screening' },
    { first_name: 'Arjun', last_name: 'Desai', email: 'arjun.desai@example.com', source: 'website',
      application_status: 'active', stage: 'Applied' },
    { first_name: 'Kavya', last_name: 'Reddy', email: 'kavya.reddy@example.com', source: 'agency',
      application_status: 'active', stage: 'Offer' }
  ].freeze
  COMPENSATION_COMPONENTS = [
    { code: 'BASIC', name: 'Basic Salary', kind: 'earning', calculation: 'fixed', default_amount: 5000,
      tags: 'taxable, pensionable', prorate: true, recurring: true, payslip_labels: "en = Basic salary" },
    { code: 'HRA', name: 'House Rent Allowance', kind: 'earning', calculation: 'percent', percent: 20, percent_of: 'base',
      tags: 'taxable', prorate: true, recurring: true, payslip_labels: "en = House rent allowance" },
    { code: 'TAX', name: 'Income Tax', kind: 'deduction', calculation: 'percent', percent: 10, percent_of: 'gross',
      tags: 'statutory', prorate: false, recurring: true, payslip_labels: "en = Income tax" },
    { code: 'PF', name: 'Employer PF', kind: 'employer', calculation: 'percent', percent: 12, percent_of: 'base',
      tags: 'pensionable', prorate: false, recurring: true, payslip_labels: "en = Employer pension" }
  ].freeze
  # Example components that exist on the pay-component list but are not part of
  # the demo salary structure (the structure page ticks the ones it uses).
  COMPENSATION_EXTRA_COMPONENTS = [
    { code: 'HOUSING', name: 'Housing allowance', kind: 'earning', calculation: 'percent', percent: 25, percent_of: 'BASIC',
      tags: 'taxable', prorate: true, recurring: true },
    { code: 'COMMUTE', name: 'Commuting allowance', kind: 'earning', calculation: 'fixed', default_amount: 100,
      tags: 'taxable', prorate: true, recurring: true },
    { code: 'PENSION', name: 'Pension (example)', kind: 'deduction', calculation: 'formula',
      formula: 'round(BASIC * 3 / 100, 2)', recurring: true },
    { code: 'HEALTH', name: 'Health insurance (example)', kind: 'deduction', calculation: 'fixed', default_amount: 150,
      recurring: true },
    { code: 'ER_PENSION', name: 'Employer pension (example)', kind: 'employer', calculation: 'percent', percent: 5,
      percent_of: 'BASIC', recurring: true },
    { code: 'UNPAID', name: 'Unpaid leave', kind: 'earning', calculation: 'formula',
      formula: '-round(BASIC / 21 * unpaid_leave_days, 2)', recurring: true }
  ].freeze
  ATTENDANCE_POLICY = {
    code: 'DEMO-STD', name: 'Demo attendance policy', timesheet_period: 'monthly', round_to_minutes: 5,
    overtime_after_hours: 8, break_after_hours: 6, break_minutes: 30, redmine_time_entries: true,
    web_clock: true, period_approval: true, grace_minutes: 10, auto_close_hours: 12,
    description: 'Seeded attendance policy: monthly timesheets, 5-minute rounding, 30-minute break after 6 hours.'
  }.freeze
  PERFORMANCE_GOALS = [
    { title: 'Ship the HR portal MVP', target_value: 100, unit: '%', weightage: 40 },
    { title: 'Reduce onboarding time by 20%', target_value: 20, unit: 'days', weightage: 30 }
  ].freeze

  module_function

  def run
    missing = required_tables.reject { |t| ActiveRecord::Base.connection.table_exists?(t) }
    unless missing.empty?
      abort("ERPmine demo data: missing tables #{missing.join(', ')} in the #{Rails.env} database. " \
            "Run: RAILS_ENV=#{Rails.env} bundle exec rake redmine:plugins:migrate NAME=redmine_wktime")
    end

    stats = Hash.new(0)
    users = User.active.order(:id).limit(5).to_a

    seed_user_details(users, stats)
    departments = seed_enumerations('DP', DEPARTMENTS, stats)
    positions = seed_enumerations('PS', POSITIONS, stats)
    grades = seed_enumerations('JG', JOB_GRADES, stats)
    centers = seed_enumerations('CC', COST_CENTERS, stats)
    assign_org_fields(users, departments, positions, grades, centers, stats)
    courses = seed_courses(stats)
    assign_courses(users, courses, stats)
    seed_onboarding(users, stats)
    seed_crm(users, stats)
    seed_hr_operations(users, departments, positions, stats)
    seed_branding(stats)

    report(stats)
  end

  # A small solid-colour PNG built in code (no image file in the repository),
  # stored the way the Branding page stores it: the plugin setting `hr_branding`.
  def seed_branding(stats)
    current = (Setting.plugin_redmine_wktime || {})['hr_branding']
    current = {} unless current.is_a?(Hash)
    return if current['logo_data'].present?

    png = demo_logo_png(160, 40, 0x1f, 0x3a, 0x5f)
    updated = current.merge('logo_filename' => 'demo-logo.png',
                            'logo_content_type' => 'image/png',
                            'logo_data' => Base64.strict_encode64(png))
    Setting.plugin_redmine_wktime = (Setting.plugin_redmine_wktime || {}).merge('hr_branding' => updated)
    stats[:branding_logo] += 1
  end

  def demo_logo_png(width, height, red, green, blue)
    require 'zlib'
    row = "\x00".b + ("%c%c%c" % [red, green, blue]).b * width
    raw = row * height
    chunk = lambda do |type, data|
      [data.bytesize].pack('N') + type + data + [Zlib.crc32(type + data)].pack('N')
    end
    header = [width, height, 8, 2, 0, 0, 0].pack('NNCCCCC')
    "\x89PNG\r\n\x1a\n".b +
      chunk.call('IHDR', header) +
      chunk.call('IDAT', Zlib::Deflate.deflate(raw)) +
      chunk.call('IEND', ''.b)
  end

  def required_tables
    %w[wk_users wk_crm_enumerations wk_trainings wk_training_assignments wk_onboarding_tasks
       wk_crm_notes wk_crm_queries wk_crm_tags wk_crm_taggings wk_crm_recent_views wk_crm_project_settings
       wk_leave_calendars wk_employee_work_calendars
       wk_public_holidays wk_holiday_groups wk_holiday_categories wk_holiday_calendars wk_holiday_assignments
       wk_announcements wk_announcement_acknowledgements wk_hr_document_categories wk_hr_documents
       wk_performance_cycles wk_performance_goals wk_performance_reviews wk_performance_plans
       wk_recruitment_stages wk_recruitment_requisitions wk_recruitment_candidates wk_recruitment_applications
       wk_compensation_components wk_compensation_structures wk_compensation_structure_lines
       wk_compensation_revisions wk_payroll_groups wk_payslip_entities wk_payslip_templates
       wk_payslip_countries wk_payroll_periods wk_payroll_runs wk_payslips wk_payslip_lines
       wk_hr_roles wk_hr_role_assignments wk_hr_webhooks wk_timesheet_requests wk_attendance_corrections
       wk_hr_audit_logs wk_attendance_policies wk_attendance_policy_assignments wk_attendances
       wk_recruitment_offers]
  end

  def seed_user_details(users, stats)
    users.each_with_index do |user, idx|
      eu = user.wk_user || WkUser.new(user_id: user.id)
      eu.join_date ||= Date.today - (365 * (idx + 1))
      eu.birth_date ||= Date.new(1990 + (idx % 5), (idx % 12) + 1, 15)
      eu.billing_rate ||= 50 + (idx * 15)
      eu.billing_currency ||= '$'
      eu.gender ||= idx.even? ? 'M' : 'F'
      eu.employee_id ||= "EMP-#{1000 + user.id}"
      if eu.save
        stats[:user_details] += 1
      else
        warn "  skipped #{user.login}: #{eu.errors.full_messages.join(', ')}"
      end
    end
  end

  def seed_enumerations(enum_type, names, stats)
    names.each_with_index.map do |name, idx|
      entry = WkCrmEnumeration.find_or_initialize_by(enum_type: enum_type, name: name)
      if entry.new_record?
        entry.position = idx + 1
        entry.active = true
        entry.is_default = idx.zero?
        entry.save!
        stats[:"enum_#{enum_type}"] += 1
      end
      entry
    end
  end

  def assign_org_fields(users, departments, positions, grades, centers, stats)
    users.each_with_index do |user, idx|
      eu = user.wk_user || WkUser.new(user_id: user.id)
      changed = false

      if eu.department_id.blank? && departments.any?
        eu.department_id = departments[idx % departments.size].id
        changed = true
      end
      if eu.position_id.blank? && positions.any?
        eu.position_id = positions[idx % positions.size].id
        changed = true
      end
      if eu.job_grade_id.blank? && grades.any?
        eu.job_grade_id = grades[idx % grades.size].id
        changed = true
      end
      if eu.cost_center_id.blank? && centers.any?
        eu.cost_center_id = centers[idx % centers.size].id
        changed = true
      end

      next unless changed

      eu.save
      stats[:org_assigned] += 1
    end
  end

  def seed_courses(stats)
    COURSES.map do |attrs|
      course = WkTraining.find_or_initialize_by(name: attrs[:name])
      if course.new_record?
        course.category = attrs[:category]
        course.is_mandatory = attrs[:mandatory]
        course.duration_hours = attrs[:hours]
        course.description = attrs[:description]
        course.active = true
        course.created_by_user_id = User.current&.id
        course.save!
        stats[:courses] += 1
      end
      course
    end
  end

  def assign_courses(users, courses, stats)
    return if users.empty? || courses.empty?

    users.each_with_index do |user, idx|
      courses.each_with_index do |course, cidx|
        next unless course.is_mandatory || cidx == (idx % courses.size)

        assignment = WkTrainingAssignment.find_or_initialize_by(training_id: course.id, user_id: user.id)
        next unless assignment.new_record?

        assignment.status = (idx + cidx).even? ? 'completed' : 'assigned'
        assignment.assigned_on = Date.today - 30
        assignment.due_date = Date.today + 30
        assignment.assigned_by_user_id = User.current&.id
        assignment.save!
        stats[:training_assignments] += 1
      end
    end
  end

  def seed_onboarding(users, stats)
    template = (Setting.plugin_redmine_wktime['wktime_onboarding_template'] rescue nil).to_s
    lines = template.strip.empty? ? DEFAULT_ONBOARDING : template.split("\n")

    has_owner = WkOnboardingTask.column_names.include?('owner')

    users.first(3).each do |user|
      # Tasks seeded before the owner column existed have no owner; the owner
      # is the task's category (the team that carries it out).
      if has_owner
        WkOnboardingTask.where(:user_id => user.id).where(:owner => [nil, '']).where.not(:category => [nil, '']).each do |task|
          task.update_column(:owner, task.category)
          stats[:onboarding_task_owners] += 1
        end
      end

      next if WkOnboardingTask.where(user_id: user.id).exists?

      position = 0
      lines.each do |line|
        name, category = line.split('|')
        name = name.to_s.strip
        next if name.empty?

        position += 1
        task = WkOnboardingTask.new(
          user_id: user.id,
          name: name,
          category: category.to_s.strip.presence,
          status: position == 1 ? 'completed' : 'pending',
          position: position,
          due_date: Date.today + (position * 7),
          created_by_user_id: User.current&.id
        )
        task.owner = category.to_s.strip.presence if has_owner
        task.save!
        stats[:onboarding_tasks] += 1
      end
    end
  end

  def seed_crm(users, stats)
    owner = users.first || User.current
    return if owner.nil?
    location_id = WkLocation.default_id || WkLocation.first&.id
    stages = seed_enumerations('SS', CRM_STAGES, stats).index_by(&:name)
    accounts = seed_crm_accounts(location_id, owner, stats)
    contacts = seed_crm_contacts(accounts, location_id, owner, stats)
    leads = seed_crm_leads(contacts, owner, stats)
    opportunities = seed_crm_opportunities(accounts, stages, owner, stats)
    seed_crm_activities(contacts, opportunities, owner, stats)
    seed_crm_notes(contacts, opportunities, owner, stats)
    seed_crm_tags(accounts, contacts, opportunities, owner, stats)
    seed_crm_query(owner, stats)
    seed_crm_recent_views(owner, contacts, opportunities, stats)
    seed_crm_project_settings(stats)
  end

  # Accounts are keyed by name AND industry so the duplicate pair (same name,
  # different industry) can be stored twice without colliding with itself.
  def seed_crm_accounts(location_id, owner, stats)
    rows = CRM_ACCOUNTS + [CRM_DUPLICATE_ACCOUNT]
    rows.each_with_object({}) do |attrs, acc|
      account = WkAccount.find_or_initialize_by(name: attrs[:name], industry: attrs[:industry])
      next acc[attrs[:name]] = account unless account.new_record?
      account.account_type = 'A'
      account.description = attrs[:description]
      account.location_id = location_id
      account.assigned_user_id = owner.id
      account.save(validate: !location_id.nil?)
      stats[:crm_accounts] += 1
      acc[attrs[:name]] = account
    end
  end

  def seed_crm_contacts(accounts, location_id, owner, stats)
    (CRM_CONTACTS + CRM_LEADS).each_with_object({}) do |attrs, acc|
      contact = WkCrmContact.find_or_initialize_by(first_name: attrs[:first_name], last_name: attrs[:last_name])
      next acc["#{attrs[:first_name]} #{attrs[:last_name]}"] = contact unless contact.new_record?
      contact.contact_type = 'C'
      contact.title = attrs[:title]
      contact.department = attrs[:department]
      contact.account_id = accounts[attrs[:account]]&.id if attrs[:account].present?
      contact.location_id = location_id
      contact.assigned_user_id = owner.id
      contact.updated_by_user_id = owner.id
      contact.address_id = find_or_create_crm_address(attrs[:email], attrs[:phone]).id
      contact.save(validate: !location_id.nil?)
      stats[:crm_contacts] += 1
      acc["#{attrs[:first_name]} #{attrs[:last_name]}"] = contact
    end
  end

  def seed_crm_leads(contacts, owner, stats)
    CRM_LEADS.each_with_object({}) do |attrs, acc|
      key = "#{attrs[:first_name]} #{attrs[:last_name]}"
      contact = contacts[key]
      next if contact.nil?
      lead = WkLead.find_or_initialize_by(contact_id: contact.id)
      next acc[key] = lead unless lead.new_record?
      lead.status = attrs[:status]
      lead.created_by_user_id = owner.id
      lead.updated_by_user_id = owner.id
      lead.save(validate: false)
      stats[:crm_leads] += 1
      acc[key] = lead
    end
  end

  def seed_crm_opportunities(accounts, stages, owner, stats)
    CRM_OPPORTUNITIES.each_with_object({}) do |attrs, acc|
      opportunity = WkOpportunity.find_or_initialize_by(name: attrs[:name])
      if opportunity.new_record?
        account = accounts[attrs[:account]]
        opportunity.amount = attrs[:amount]
        opportunity.probability = attrs[:probability]
        opportunity.currency = '$'
        opportunity.close_date = Date.today + attrs[:close_in_days]
        opportunity.parent_type = 'WkAccount'
        opportunity.parent_id = account&.id
        opportunity.assigned_user_id = owner.id
        opportunity.created_by_user_id = owner.id
        opportunity.updated_by_user_id = owner.id
        opportunity.save
        stats[:crm_opps] += 1
      end
      ensure_crm_stage(opportunity, stages[attrs[:stage]], owner)
      acc[attrs[:name]] = opportunity
    end
  end

  # The sales stage lives in wk_statuses: one row per opportunity, status is the
  # WkCrmEnumeration id of the stage (enum_type 'SS').
  def ensure_crm_stage(opportunity, stage, owner)
    return if stage.nil?
    status = WkStatus.find_or_initialize_by(status_for_type: 'WkOpportunity', status_for_id: opportunity.id)
    status.status = stage.id.to_s
    status.status_date = Time.current
    status.status_by_id = owner.id
    status.save
  end

  def seed_crm_activities(contacts, opportunities, owner, stats)
    CRM_ACTIVITIES.each do |attrs|
      contact = contacts[attrs[:contact]]
      next if contact.nil?
      name = attrs[:name]
      activity = WkCrmActivity.find_or_initialize_by(name: name, parent_type: 'WkCrmContact', parent_id: contact.id)
      next unless activity.new_record?
      activity.activity_type = attrs[:activity_type]
      activity.status = attrs[:status]
      activity.start_date = Time.current + attrs[:start_in_days].days
      activity.assigned_user_id = owner.id
      activity.created_by_user_id = owner.id
      activity.updated_by_user_id = owner.id
      activity.reminder_on = Date.today + attrs[:reminder_in_days]
      activity.reminder_done = false
      activity.save
      stats[:crm_activities] += 1
    end
  end

  def seed_crm_notes(contacts, opportunities, owner, stats)
    CRM_NOTES.each do |attrs|
      record = contacts[attrs[:record]] || opportunities[attrs[:record]]
      next if record.nil?
      note = WkCrmNote.find_or_initialize_by(noteable_type: record.class.name, noteable_id: record.id,
                                             note: attrs[:note])
      next unless note.new_record?
      note.user_id = owner.id
      note.is_private = attrs[:private]
      note.save
      stats[:crm_notes] += 1
    end
  end

  def seed_crm_tags(accounts, contacts, opportunities, owner, stats)
    CRM_TAG_ASSIGNMENTS.each do |tag_name, record_names|
      record_names.each do |name|
        record = accounts[name] || contacts[name] || opportunities[name]
        next if record.nil?
        before = record.crm_taggings.count
        record.add_tag(tag_name, owner)
        stats[:crm_tags] += 1 if record.crm_taggings.count > before
      end
    end
  end

  def seed_crm_query(owner, stats)
    query = WkCrmQuery.find_or_initialize_by(user_id: owner.id, target: 'wklead', name: 'Demo - my open leads')
    return unless query.new_record?
    query.filters = { 'status' => ['N', 'A', 'IP'] }.to_json
    query.is_shared = true
    query.save
    stats[:crm_queries] += 1
  end

  def seed_crm_recent_views(owner, contacts, opportunities, stats)
    [contacts['Asha Rao'], opportunities['Globex - field service upgrade']].each do |record|
      next if record.nil?
      before = WkCrmRecentView.where(user_id: owner.id, viewable_type: record.class.name, viewable_id: record.id).count
      WkCrmRecentView.record(owner, record)
      stats[:crm_recent_views] += 1 if before.zero?
    end
  end

  def seed_crm_project_settings(stats)
    project = Project.active.order(:id).first
    return if project.nil?
    WkCrmProjectSetting::FEATURES.each_key do |feature|
      row = WkCrmProjectSetting.find_or_initialize_by(project_id: project.id, name: feature)
      next unless row.new_record?
      row.value = '1'
      row.save
      stats[:crm_project_settings] += 1
    end
  end

  def find_or_create_crm_address(email, phone)
    existing = WkAddress.where(email: email).first
    return existing if existing.present?
    WkAddress.create(email: email.presence, work_phone: phone.presence)
  end


  # ---------------------------------------------------------------------------
  # HR operations: holidays, announcements, documents, performance, recruitment,
  # compensation and payroll, access roles, webhooks, requests and the audit log.
  # ---------------------------------------------------------------------------
  def seed_hr_operations(users, departments, positions, stats)
    seed_holiday_data(users, stats)
    seed_announcements(users, stats)
    seed_documents(users, stats)
    seed_performance(users, stats)
    seed_recruitment(users, departments, positions, stats)
    seed_attendance_admin(users, stats)
    seed_compensation_and_payroll(users, stats)
    seed_access_and_webhooks(users, stats)
    seed_requests_and_audit(users, stats)
  end

  def seed_holiday_data(users, stats)
    location_id = WkLocation.default_id || WkLocation.first&.id
    year = Date.current.year
    PUBLIC_HOLIDAYS.each do |attrs|
      date = Date.new(year, attrs[:month], attrs[:day])
      holiday = WkPublicHoliday.find_or_initialize_by(:holiday_date => date, :description => attrs[:name])
      next unless holiday.new_record?
      holiday.location_id = location_id
      holiday.is_optional = attrs[:optional]
      holiday.created_by_user_id = User.current&.id
      holiday.save!
      stats[:public_holidays] += 1
    end

    HOLIDAY_GROUPS.each do |attrs|
      group = WkHolidayGroup.find_or_initialize_by(:code => attrs[:code])
      next unless group.new_record?
      group.name = attrs[:name]
      group.description = attrs[:description]
      group.active = true
      group.created_by_user_id = User.current&.id
      group.save!
      stats[:holiday_groups] += 1
    end

    HOLIDAY_CATEGORIES.each do |attrs|
      category = WkHolidayCategory.find_or_initialize_by(:code => attrs[:code])
      next unless category.new_record?
      category.name = attrs[:name]
      category.active = true
      category.save!
      stats[:holiday_categories] += 1
    end

    # The working calendar every work-calendar picker needs: without one,
    # /wkleaveadmin/calendars and /wkholidayadmin/work_calendars have nothing to
    # list and the work-calendar form has an empty select.
    working = WkLeaveCalendar.find_or_initialize_by(:name => 'Standard 8h')
    if working.new_record?
      working.working_days = '1,2,3,4,5'
      working.hours_per_day = 8
      working.active = true
      working.save!
      stats[:leave_calendars] += 1
    end
    stats[:employee_work_calendars] += seed_employee_work_calendars(working)

    calendar = WkHolidayCalendar.find_or_initialize_by(:name => 'Default calendar', :year => year)
    if calendar.new_record?
      calendar.location_ids = location_id.to_s
      calendar.active = true
      calendar.save!
      stats[:holiday_calendars] += 1
    end

    assignment = WkHolidayAssignment.find_or_initialize_by(:holiday_calendar_id => calendar.id,
                                                          :target_kind => 'global')
    if assignment.new_record?
      assignment.active = true
      assignment.created_by_user_id = User.current&.id
      assignment.save!
      stats[:holiday_assignments] += 1
    end
  end

  # One row per active user, effective from the start of the leave year, so the
  # holiday setup's work-calendar list shows who works which week.
  def seed_employee_work_calendars(working_calendar)
    created = 0
    User.active.order(:id).limit(20).each do |user|
      row = WkEmployeeWorkCalendar.find_or_initialize_by(:user_id => user.id,
                                                         :leave_calendar_id => working_calendar.id,
                                                         :effective_from => Date.current.beginning_of_year)
      next if row.persisted?

      row.effective_to = nil
      row.save!
      created += 1
    end
    created
  end

  def seed_announcements(users, stats)
    ANNOUNCEMENTS.each do |attrs|
      announcement = WkAnnouncement.find_or_initialize_by(:title => attrs[:title])
      next unless announcement.new_record?
      announcement.body = attrs[:body]
      announcement.audience_kind = attrs[:audience_kind]
      announcement.status = attrs[:status]
      announcement.publish_mode = 'now'
      announcement.publish_at = attrs[:status] == 'published' ? Time.current : nil
      announcement.requires_acknowledgement = attrs[:requires_acknowledgement]
      announcement.send_email = false
      announcement.created_by_user_id = User.current&.id
      announcement.save!
      stats[:announcements] += 1
      next unless attrs[:requires_acknowledgement] && users.any?
      ack = WkAnnouncementAcknowledgement.find_or_initialize_by(:announcement_id => announcement.id,
                                                               :user_id => users.first.id)
      next unless ack.new_record?
      ack.acknowledged_at = Time.current
      ack.save!
      stats[:announcement_acks] += 1
    end
  end

  def seed_documents(users, stats)
    categories = HR_DOCUMENT_CATEGORIES.each_with_object({}) do |attrs, map|
      category = WkHrDocumentCategory.find_or_initialize_by(:code => attrs[:code])
      if category.new_record?
        category.name = attrs[:name]
        category.confidentiality = attrs[:confidentiality]
        category.visible_to_employee = true
        category.active = true
        category.save!
        stats[:document_categories] += 1
      end
      map[attrs[:name]] = category
    end

    users.first(3).each do |user|
      HR_DOCUMENTS.each do |attrs|
        category = categories[attrs[:category]]
        document = WkHrDocument.find_or_initialize_by(:user_id => user.id, :title => attrs[:title])
        next unless document.new_record?
        document.category_id = category&.id
        document.issued_on = Date.current - 60
        document.expires_on = attrs[:expires_in_days].present? ? Date.current + attrs[:expires_in_days] : nil
        document.confidentiality = attrs[:confidentiality]
        document.visible_to_employee = true
        document.requires_acknowledgement = attrs[:requires_acknowledgement]
        document.description = "Demo document: #{attrs[:title]}"
        document.created_by_user_id = User.current&.id
        document.save!
        stats[:hr_documents] += 1
      end
    end
  end

  def seed_performance(users, stats)
    return if users.empty?

    cycle = WkPerformanceCycle.find_or_initialize_by(:name => "FY #{Date.current.year} review")
    if cycle.new_record?
      cycle.starts_on = Date.current.beginning_of_year
      cycle.ends_on = Date.current.end_of_year
      cycle.status = 'active'
      cycle.save!
      stats[:performance_cycles] += 1
    end

    users.first(3).each_with_index do |user, idx|
      PERFORMANCE_GOALS.each_with_index do |attrs, gi|
        goal = WkPerformanceGoal.find_or_initialize_by(:employee_id => user.id, :cycle_id => cycle.id,
                                                      :title => attrs[:title])
        next unless goal.new_record?
        goal.goal_scope = 'employee'
        goal.description = "Demo objective: #{attrs[:title]}"
        goal.target_value = attrs[:target_value]
        goal.actual_value = (idx + gi).even? ? attrs[:target_value] : attrs[:target_value] / 2
        goal.unit = attrs[:unit]
        goal.weightage = attrs[:weightage]
        goal.period_start = cycle.starts_on
        goal.period_end = cycle.ends_on
        goal.progress = (idx + gi).even? ? 100 : 50
        goal.status = 'active'
        goal.save!
        stats[:performance_goals] += 1
      end

      review = WkPerformanceReview.find_or_initialize_by(:cycle_id => cycle.id, :employee_id => user.id,
                                                        :reviewer_id => users.first.id, :kind => 'manager')
      if review.new_record?
        review.status = idx.even? ? 'submitted' : 'draft'
        review.rating = idx.even? ? 4 : nil
        review.achievements = 'Delivered the demo objectives.'
        review.due_on = Date.current + 14
        review.submitted_at = idx.even? ? Time.current : nil
        review.save!
        stats[:performance_reviews] += 1
      end

      plan = WkPerformancePlan.find_or_initialize_by(:employee_id => user.id,
                                                    :title => 'Demo improvement plan')
      if plan.new_record?
        plan.period_start = Date.current.beginning_of_month
        plan.period_end = Date.current.end_of_month
        plan.objectives_met = 1
        plan.objectives_total = 2
        plan.status = 'active'
        plan.notes = 'Seeded improvement plan.'
        plan.save!
        stats[:performance_plans] += 1
      end
    end
  end

  def seed_recruitment(users, departments, positions, stats)
    stages = RECRUITMENT_STAGES.each_with_index.each_with_object({}) do |(attrs, idx), map|
      stage = WkRecruitmentStage.find_or_initialize_by(:code => attrs[:code])
      if stage.new_record?
        stage.name = attrs[:name]
        stage.stage_kind = attrs[:kind]
        stage.sort_order = idx + 1
        stage.status = 'active'
        stage.save!
        stats[:recruitment_stages] += 1
      end
      map[attrs[:name]] = stage
    end

    requisition = WkRecruitmentRequisition.find_or_initialize_by(:reference => RECRUITMENT_REQUISITION[:reference])
    if requisition.new_record?
      requisition.title = RECRUITMENT_REQUISITION[:title]
      requisition.department_id = departments.first&.id
      requisition.position_id = positions.first&.id
      requisition.location_id = WkLocation.default_id || WkLocation.first&.id
      requisition.employment_type = RECRUITMENT_REQUISITION[:employment_type]
      requisition.headcount = RECRUITMENT_REQUISITION[:headcount]
      requisition.target_start = Date.current + 30
      requisition.hiring_manager_id = users.first&.id
      requisition.description = RECRUITMENT_REQUISITION[:description]
      requisition.status = RECRUITMENT_REQUISITION[:status]
      requisition.allow_internal_applications = true
      requisition.allow_referrals = true
      requisition.save!
      stats[:recruitment_requisitions] += 1
    end

    RECRUITMENT_CANDIDATES.each do |attrs|
      candidate = WkRecruitmentCandidate.find_or_initialize_by(:email => attrs[:email])
      if candidate.new_record?
        candidate.first_name = attrs[:first_name]
        candidate.last_name = attrs[:last_name]
        candidate.phone = '555-0199'
        candidate.source = attrs[:source]
        candidate.consent_on = Date.current - 7
        candidate.save!
        stats[:recruitment_candidates] += 1
      end
      application = WkRecruitmentApplication.find_or_initialize_by(:requisition_id => requisition.id,
                                                                 :candidate_id => candidate.id)
      next unless application.new_record?
      application.stage_id = stages[attrs[:stage]]&.id
      application.status = attrs[:application_status]
      application.applied_on = Date.current - 5
      application.save!
      stats[:recruitment_applications] += 1
    end

    seed_recruitment_activity(requisition, stages, stats)
  end

  # One scheduled interview and one draft offer, so the application page's
  # Interviews and Offers panels have rows.
  def seed_recruitment_activity(requisition, stages, stats)
    interview_application = WkRecruitmentApplication.includes(:candidate)
                                                     .where(:requisition_id => requisition.id)
                                                     .detect { |a| a.stage_id == stages['Interview']&.id }
    if interview_application.present?
      interview = WkRecruitmentInterview.find_or_initialize_by(:application_id => interview_application.id,
                                                               :scheduled_at => (Date.current + 2).beginning_of_day + 10.hours)
      if interview.new_record?
        interview.duration_minutes = 60
        interview.interview_kind = 'video'
        interview.meeting_place = 'https://meet.example.com/demo-interview'
        interview.location = interview.meeting_place
        interview.interviewer_ids = User.active.order(:id).limit(1).pluck(:id).join(',')
        interview.interviewer = User.active.order(:id).first&.name
        interview.status = 'scheduled'
        interview.notes = 'Seeded panel interview.'
        interview.save!
        stats[:recruitment_interviews] += 1
      end
    end

    offer_application = WkRecruitmentApplication.includes(:candidate)
                                                 .where(:requisition_id => requisition.id)
                                                 .detect { |a| a.stage_id == stages['Offer']&.id }
    return if offer_application.nil?
    offer = WkRecruitmentOffer.find_or_initialize_by(:application_id => offer_application.id)
    return unless offer.new_record?
    offer.proposed_start_on = Date.current + 30
    offer.position_id = requisition.position_id
    offer.notes = 'Seeded draft offer.'
    offer.status = 'draft'
    offer.save!
    stats[:recruitment_offers] += 1
  end

  # Attendance administration: the policy the scrap's form describes, its
  # organization assignment and a couple of clocked days, so the attendance
  # admin pages, the team roster and "my attendance" have data.
  def seed_attendance_admin(users, stats)
    policy = WkAttendancePolicy.find_or_initialize_by(:code => ATTENDANCE_POLICY[:code])
    if policy.new_record?
      ATTENDANCE_POLICY.each { |field, value| policy.send("#{field}=", value) if policy.respond_to?("#{field}=") }
      policy.status = 'active'
      policy.save!
      stats[:attendance_policies] += 1
    else
      # Policies seeded before the grace / auto-close columns existed carry no
      # values; fill only the blanks so a hand-edited policy is left alone.
      columns = WkAttendancePolicy.column_names
      changed = false
      if columns.include?('grace_minutes') && policy.grace_minutes.blank?
        policy.grace_minutes = ATTENDANCE_POLICY[:grace_minutes]
        changed = true
      end
      if columns.include?('auto_close_hours') && policy.auto_close_hours.blank?
        policy.auto_close_hours = ATTENDANCE_POLICY[:auto_close_hours]
        changed = true
      end
      if changed
        policy.save!
        stats[:attendance_policy_updates] += 1
      end
    end

    assignment = WkAttendancePolicyAssignment.find_or_initialize_by(:policy_id => policy.id,
                                                                    :target_kind => 'organization')
    if assignment.new_record?
      assignment.active = true
      assignment.effective_from = Date.current.beginning_of_year
      assignment.save!
      stats[:attendance_policy_assignments] += 1
    end

    users.first(2).each do |user|
      [[Date.current, 9, 17.5], [Date.current - 1, 9, 18]].each do |day, from_hour, to_hour|
        start_at = Time.zone.local(day.year, day.month, day.day, from_hour, 0)
        next if WkAttendance.exists?(:user_id => user.id, :start_time => start_at)
        punch = WkAttendance.new(:user_id => user.id, :start_time => start_at,
                                 :end_time => start_at + (to_hour - from_hour).hours,
                                 :hours => (to_hour - from_hour).round(2))
        punch.save!
        stats[:attendance_punches] += 1
      end
    end
  end

  def seed_compensation_and_payroll(users, stats)
    components = COMPENSATION_COMPONENTS.each_with_index.each_with_object({}) do |(attrs, idx), map|
      component = WkCompensationComponent.find_or_initialize_by(:code => attrs[:code])
      if component.new_record?
        fill_component(component, attrs, idx + 1)
        component.save!
        stats[:compensation_components] += 1
      end
      map[attrs[:code]] = component
    end

    COMPENSATION_EXTRA_COMPONENTS.each_with_index do |attrs, idx|
      component = WkCompensationComponent.find_or_initialize_by(:code => attrs[:code])
      next unless component.new_record?
      fill_component(component, attrs, COMPENSATION_COMPONENTS.size + idx + 1)
      component.save!
      stats[:compensation_components] += 1
    end

    structure = WkCompensationStructure.find_or_initialize_by(:code => 'DEMO-STD')
    if structure.new_record?
      structure.name = 'Demo standard structure'
      structure.currency = 'INR'
      structure.country_code = 'IN'
      structure.status = 'active'
      structure.description = 'Seeded salary structure.'
      structure.save!
      stats[:compensation_structures] += 1
    end

    COMPENSATION_COMPONENTS.each_with_index do |attrs, idx|
      component = components[attrs[:code]]
      next if component.nil?
      line = WkCompensationStructureLine.find_or_initialize_by(:structure_id => structure.id,
                                                               :component_id => component.id)
      next unless line.new_record?
      line.use = 'yes'
      line.amount = attrs[:default_amount]
      line.sort_order = idx + 1
      line.save!
      stats[:compensation_structure_lines] += 1
    end

    payroll_group = WkPayrollGroup.find_or_initialize_by(:name => 'Demo monthly payroll')
    if payroll_group.new_record?
      payroll_group.description = 'Seeded monthly payroll group.'
      payroll_group.active = true
      payroll_group.country_code = 'IN'
      payroll_group.save!
      stats[:payroll_groups] += 1
    end

    entity = WkPayslipEntity.find_or_initialize_by(:code => 'DEMO')
    if entity.new_record?
      entity.name = 'Demo Company'
      entity.legal_name = 'Demo Company Private Limited'
      entity.country_code = 'IN'
      entity.default_currency = 'INR'
      entity.reference_pattern = WkPayslipEntity::DEFAULT_REFERENCE_PATTERN
      entity.fiscal_year_start_month = 4
      entity.status = 'active'
      entity.contact_email = 'payroll@demo.example'
      entity.created_by_user_id = User.current&.id
      entity.save!
      stats[:payslip_entities] += 1
    end

    template = WkPayslipTemplate.find_or_initialize_by(:name => 'Demo payslip template')
    if template.new_record?
      template.description = 'Seeded payslip template.'
      template.body = 'Payslip for {{period_name}} - {{employee_name}}'
      template.active = true
      template.save!
      stats[:payslip_templates] += 1
    end

    country = WkPayslipCountry.find_or_initialize_by(:code => 'IN')
    if country.new_record?
      country.country = 'India'
      country.active = true
      country.tax_rate = 10
      country.region_code = 'IN'
      country.default_language = 'en'
      country.payroll_frequency = 'monthly'
      country.currency = 'INR'
      country.currency_symbol = 'Rs'
      country.symbol_position = 'before'
      country.space_between_symbol = true
      country.decimal_mark = '.'
      country.thousands_separator = ','
      country.digit_grouping = 'indian'
      country.decimal_places = 2
      country.date_format = '%d/%m/%Y'
      country.visible_fields = 'employee_number,department,position,location,date_of_joining,legal_name,address'
      country.save!
      stats[:payslip_countries] += 1
    end

    if users.any?
      users.first(2).each_with_index do |user, idx|
        revision = WkCompensationRevision.find_or_initialize_by(:employee_id => user.id,
                                                               :effective_from => Date.current.beginning_of_month)
        next unless revision.new_record?
        revision.pay_basis = 'monthly'
        revision.base_amount = 5000 + (idx * 500)
        revision.currency = 'INR'
        revision.structure_id = structure.id
        revision.payroll_group_id = payroll_group.id
        revision.reason_code = 'demo'
        revision.justification = 'Seeded initial salary.'
        revision.status = 'applied'
        revision.created_by_user_id = User.current&.id
        revision.save!
        stats[:compensation_revisions] += 1
      end
    end

    seed_payroll_periods(users, components, stats)
  end

  # The pay-component form fields (see the component form the scrap describes).
  def fill_component(component, attrs, sort_order)
    component.name = attrs[:name]
    component.kind = attrs[:kind]
    component.calculation = attrs[:calculation]
    component.default_amount = attrs[:default_amount]
    component.percent = attrs[:percent]
    component.percent_of = attrs[:percent_of]
    component.formula = attrs[:formula]
    component.tags = attrs[:tags]
    component.labels = attrs[:payslip_labels]
    component.prorate = attrs[:prorate] ? true : false
    component.recurring = attrs.key?(:recurring) ? attrs[:recurring] : true
    component.effective_from = Date.current.beginning_of_year
    component.sort_order = sort_order
    component.status = 'active'
  end

  def seed_payroll_periods(users, components, stats)
    current = Date.current
    periods = [
      [(current - 1.month).beginning_of_month, (current - 1.month).end_of_month, 'closed'],
      [current.beginning_of_month, current.end_of_month, 'open']
    ]
    periods.each_with_index do |(starts_on, ends_on, status), pidx|
      name = starts_on.strftime('%B %Y')
      period = WkPayrollPeriod.find_or_initialize_by(:name => name)
      if period.new_record?
        period.starts_on = starts_on
        period.ends_on = ends_on
        period.status = status
        period.save!
        stats[:payroll_periods] += 1
      end
      next unless pidx.zero? # payslips for the closed previous month

      run = WkPayrollRun.find_or_initialize_by(:period_id => period.id)
      if run.new_record?
        run.status = 'completed'
        run.started_at = starts_on + 25.days
        run.completed_at = starts_on + 25.days + 2.hours
        run.save!
        stats[:payroll_runs] += 1
      end

      users.first(3).each_with_index do |user, idx|
        payslip = WkPayslip.find_or_initialize_by(:user_id => user.id, :period_name => name)
        next unless payslip.new_record?
        base = 5000 + (idx * 500)
        hra = (base * 0.2).round(2)
        tax = (base * 0.1).round(2)
        pf = (base * 0.12).round(2)
        gross = (base + hra).round(2)
        net = (gross - tax).round(2)
        payslip.payroll_run_id = run.id
        payslip.gross = gross
        payslip.deductions = tax
        payslip.net = net
        payslip.status = 'paid'
        payslip.issued_on = ends_on
        payslip.currency = 'INR'
        payslip.calculated_at = ends_on
        payslip.save!
        stats[:payslips] += 1

        [['BASIC', 'Basic Salary', 'earning', base], ['HRA', 'House Rent Allowance', 'earning', hra],
         ['TAX', 'Income Tax', 'deduction', tax], ['PF', 'Employer PF', 'employer', pf]].each_with_index do |(code, label, kind, amount), lidx|
          line = WkPayslipLine.find_or_initialize_by(:payslip_id => payslip.id, :code => code)
          next unless line.new_record?
          line.name = label
          line.kind = kind
          line.amount = amount
          line.component_id = components[code]&.id
          line.sort_order = lidx + 1
          line.save!
          stats[:payslip_lines] += 1
        end
      end

      slips = WkPayslip.where(:period_name => name)
      run.update_columns(:employee_count => slips.count,
                         :total_gross => slips.sum(:gross).to_f,
                         :total_net => slips.sum(:net).to_f)
    end
  end

  def seed_access_and_webhooks(users, stats)
    roles = [
      { name: 'HR Administrator', description: 'Full HR administration (demo role).',
        permissions: WkaccessHelper::PERMISSIONS },
      { name: 'Recruiter', description: 'Recruitment pipeline (demo role).',
        permissions: ['View requisitions and pipelines', 'Create and manage requisitions',
                      'Manage candidates and the pipeline', 'View candidate contact details',
                      'Schedule interviews', 'Submit interview feedback',
                      'Prepare and record job offers', 'Configure recruitment'] }
    ]
    roles.each do |attrs|
      role = WkHrRole.find_or_initialize_by(:name => attrs[:name])
      next unless role.new_record?
      role.description = attrs[:description]
      role.permissions = attrs[:permissions].join("\n")
      role.active = true
      role.created_by_user_id = User.current&.id
      role.save!
      stats[:hr_roles] += 1
    end

    admin_role = WkHrRole.find_by(:name => 'HR Administrator')
    if admin_role && users.any?
      assignment = WkHrRoleAssignment.find_or_initialize_by(:role_id => admin_role.id,
                                                           :user_id => users.first.id)
      if assignment.new_record?
        assignment.scope = 'all'
        assignment.valid_from = Date.current
        assignment.valid_to = Date.current + 1.year
        assignment.created_by_user_id = User.current&.id
        assignment.save!
        stats[:hr_role_assignments] += 1
      end
    end

    webhook = WkHrWebhook.find_or_initialize_by(:name => 'Demo HR webhook')
    if webhook.new_record?
      webhook.url = 'https://example.com/erpmine-webhook'
      webhook.secret = SecureRandom.hex(16)
      webhook.active = true
      webhook.events = "employee.hired\nemployee.updated\nemployment.changed"
      webhook.created_by_user_id = User.current&.id
      webhook.save!
      stats[:hr_webhooks] += 1
    end
  end

  def seed_requests_and_audit(users, stats)
    return if users.empty?

    request = WkTimesheetRequest.find_or_initialize_by(:user_id => users.first.id,
                                                      :from_date => Date.current.beginning_of_month,
                                                      :to_date => Date.current.end_of_month)
    if request.new_record?
      request.state = 'pending'
      request.requested_at = Time.current - 1.day
      request.note = 'Demo timesheet approval request.'
      request.save!
      stats[:timesheet_requests] += 1
    end

    correction = WkAttendanceCorrection.find_or_initialize_by(:user_id => users.first.id,
                                                             :work_on => Date.current - 1)
    if correction.new_record?
      correction.clock_in = '09:00'
      correction.clock_out = '18:00'
      correction.reason = 'Forgot to clock out (demo).'
      correction.state = 'pending'
      correction.save!
      stats[:attendance_corrections] += 1
    end

    return if WkHrAuditLog.exists?(:action => 'demo.seeded')
    WkHrAuditLog.create!(:occurred_at => Time.current, :user_id => User.current&.id,
                         :action => 'demo.seeded', :employee_id => users.first.id,
                         :employee_number => users.first.wk_user&.employee_id,
                         :details => 'Demo data seeded by the sample_data task.')
    stats[:hr_audit_logs] += 1
  end

  def report(stats)
    puts 'ERPmine demo data seeded:'
    puts "  user details updated      : #{stats[:user_details]}"
    puts "  org fields assigned       : #{stats[:org_assigned]}"
    puts "  departments created       : #{stats[:enum_DP]}"
    puts "  positions created         : #{stats[:enum_PS]}"
    puts "  job grades created        : #{stats[:enum_JG]}"
    puts "  cost centers created      : #{stats[:enum_CC]}"
    puts "  training courses created  : #{stats[:courses]}"
    puts "  training assignments      : #{stats[:training_assignments]}"
    puts "  onboarding tasks created  : #{stats[:onboarding_tasks]}"
    puts "  onboarding task owners    : #{stats[:onboarding_task_owners]}"
    puts "  CRM accounts created      : #{stats[:crm_accounts]}"
    puts "  CRM contacts created      : #{stats[:crm_contacts]}"
    puts "  CRM leads created         : #{stats[:crm_leads]}"
    puts "  CRM opportunities created : #{stats[:crm_opps]}"
    puts "  CRM activities created    : #{stats[:crm_activities]}"
    puts "  CRM notes created         : #{stats[:crm_notes]}"
    puts "  CRM tags attached         : #{stats[:crm_tags]}"
    puts "  CRM saved filters created : #{stats[:crm_queries]}"
    puts "  CRM recent views created  : #{stats[:crm_recent_views]}"
    puts "  CRM project settings      : #{stats[:crm_project_settings]}"
    puts "  public holidays created   : #{stats[:public_holidays]}"
    puts "  holiday groups created    : #{stats[:holiday_groups]}"
    puts "  holiday categories        : #{stats[:holiday_categories]}"
    puts "  working calendars         : #{stats[:leave_calendars]}"
    puts "  employee work calendars   : #{stats[:employee_work_calendars]}"
    puts "  holiday calendars         : #{stats[:holiday_calendars]}"
    puts "  holiday assignments       : #{stats[:holiday_assignments]}"
    puts "  announcements created     : #{stats[:announcements]}"
    puts "  announcement acks         : #{stats[:announcement_acks]}"
    puts "  document categories       : #{stats[:document_categories]}"
    puts "  HR documents created      : #{stats[:hr_documents]}"
    puts "  performance cycles        : #{stats[:performance_cycles]}"
    puts "  performance goals         : #{stats[:performance_goals]}"
    puts "  performance reviews       : #{stats[:performance_reviews]}"
    puts "  performance plans         : #{stats[:performance_plans]}"
    puts "  recruitment stages        : #{stats[:recruitment_stages]}"
    puts "  recruitment requisitions  : #{stats[:recruitment_requisitions]}"
    puts "  recruitment candidates    : #{stats[:recruitment_candidates]}"
    puts "  recruitment applications  : #{stats[:recruitment_applications]}"
    puts "  compensation components   : #{stats[:compensation_components]}"
    puts "  compensation structures   : #{stats[:compensation_structures]}"
    puts "  compensation revisions    : #{stats[:compensation_revisions]}"
    puts "  payroll groups            : #{stats[:payroll_groups]}"
    puts "  payslip entities          : #{stats[:payslip_entities]}"
    puts "  payslip templates         : #{stats[:payslip_templates]}"
    puts "  payslip countries         : #{stats[:payslip_countries]}"
    puts "  payroll periods           : #{stats[:payroll_periods]}"
    puts "  payroll runs              : #{stats[:payroll_runs]}"
    puts "  payslips created          : #{stats[:payslips]}"
    puts "  payslip lines             : #{stats[:payslip_lines]}"
    puts "  HR access roles           : #{stats[:hr_roles]}"
    puts "  HR role assignments       : #{stats[:hr_role_assignments]}"
    puts "  HR webhooks               : #{stats[:hr_webhooks]}"
    puts "  attendance policies       : #{stats[:attendance_policies]}"
    puts "  policy grace/auto-close   : #{stats[:attendance_policy_updates]}"
    puts "  attendance assignments    : #{stats[:attendance_policy_assignments]}"
    puts "  attendance punches        : #{stats[:attendance_punches]}"
    puts "  recruitment interviews    : #{stats[:recruitment_interviews]}"
    puts "  recruitment offers        : #{stats[:recruitment_offers]}"
    puts "  timesheet requests        : #{stats[:timesheet_requests]}"
    puts "  attendance corrections    : #{stats[:attendance_corrections]}"
    puts "  audit log rows            : #{stats[:hr_audit_logs]}"
    puts "  branding logo             : #{stats[:branding_logo]}"
    puts 'Existing records were left untouched (idempotent; only blank columns are filled).'
  end
end

namespace :redmine do
  namespace :wktime do
    desc 'Seed ERPmine demo data (HR details, org structure, courses, training, onboarding, HR operations and CRM)'
    task sample_data: :environment do
      WktimeSampleData.run
    end
  end
end
