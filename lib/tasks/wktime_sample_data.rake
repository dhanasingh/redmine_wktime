# Seeds demo data for ERPmine so the HR pages are populated on a fresh install.
# Idempotent: safe to run multiple times.
#
#   bundle exec rake redmine:wktime:sample_data RAILS_ENV=production
#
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

  module_function

  def run
    missing = required_tables.reject { |t| ActiveRecord::Base.connection.table_exists?(t) }
    unless missing.empty?
      abort("ERPmine demo data: missing tables #{missing.join(', ')}. " \
            'Run: bundle exec rake redmine:plugins:migrate NAME=redmine_wktime')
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

    report(stats)
  end

  def required_tables
    %w[wk_users wk_crm_enumerations wk_trainings wk_training_assignments wk_onboarding_tasks]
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

    users.first(3).each do |user|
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
        task.save!
        stats[:onboarding_tasks] += 1
      end
    end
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
    puts 'Existing records were left untouched (idempotent).'
  end
end

namespace :redmine do
  namespace :wktime do
    desc 'Seed ERPmine demo data (HR details, org structure, courses, training and onboarding)'
    task sample_data: :environment do
      WktimeSampleData.run
    end
  end
end
