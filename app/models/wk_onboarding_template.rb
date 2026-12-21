class WkOnboardingTemplate < ApplicationRecord
  validates_presence_of :name
  scope :active, -> { where(:active => true) }

  KINDS = %w[onboarding offboarding].freeze
  # The task row fields of the checklist template, in the order they are stored
  # in the pipe separated tasks column.
  TASK_FIELDS = %w[title item_kind assignee_rule assignee_role_id assignee_user_id due_offset_days description].freeze
  ITEM_KINDS = %w[task asset_return access_revocation probation_review].freeze
  ASSIGNEE_RULES = %w[hr_role manager employee department_head user].freeze

  def task_lines
    tasks.to_s.split("\n").map(&:strip).reject(&:blank?)
  end

  # One hash per task line: the task lines are pipe separated in TASK_FIELDS order.
  def task_rows
    task_lines.map do |line|
      values = line.split('|', -1).map { |v| v.to_s.strip }
      TASK_FIELDS.each_with_index.each_with_object({}) { |(field, i), row| row[field] = values[i].to_s }
    end
  end

  def self.blank_task_row
    TASK_FIELDS.each_with_object({}) { |field, row| row[field] = '' }
  end

  def self.serialise_task_row(row)
    TASK_FIELDS.map { |field| row[field].to_s.strip }.join('|')
  end

  # Creates the pending checklist tasks of this template for an employee. The
  # anchor date is the reference the per-task due offsets count from.
  def self.create_tasks_for(template, employee, anchor_date, created_by_user_id)
    created = 0
    position = WkOnboardingTask.where(:user_id => employee.id).maximum(:position).to_i
    template.task_rows.each do |row|
      title = row['title'].to_s
      next if title.empty?
      position += 1
      due = row['due_offset_days'].to_s
      due_date = due.empty? ? nil : (anchor_date.to_date + due.to_i)
      task = WkOnboardingTask.new(:user_id => employee.id, :name => title, :category => row['item_kind'].presence,
                                  :status => 'pending', :position => position, :due_date => due_date,
                                  :owner => owner_for(row, employee),
                                  :notes => row['description'].presence, :created_by_user_id => created_by_user_id)
      created += 1 if task.save
    end
    created
  end

  # The person a task row is assigned to, as shown on the checklist: the named
  # user, the HR role that covers the employee, or the employee/manager.
  def self.owner_for(row, employee)
    rule = row['assignee_rule'].to_s
    case rule
    when 'user'
      User.find_by(:id => row['assignee_user_id']).try(:name)
    when 'hr_role'
      WkHrRole.find_by(:id => row['assignee_role_id']).try(:name)
    when 'manager'
      employee.parent_id.present? ? User.find_by(:id => employee.parent_id).try(:name) : nil
    when 'employee'
      employee.name
    when 'department_head'
      I18n.t(:label_wk_assignee_department_head)
    else
      row['assignee_rule'].presence
    end
  end
end
