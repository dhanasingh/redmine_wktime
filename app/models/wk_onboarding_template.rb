class WkOnboardingTemplate < ApplicationRecord
  validates_presence_of :name
  scope :active, -> { where(:active => true) }

  KINDS = %w[onboarding offboarding].freeze
  TASK_FIELDS = %w[title kind assigned_to role redmine_login due_days description].freeze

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
  # reference date anchors the per-task due dates.
  def self.create_tasks_for(template, employee, reference_date, created_by_user_id)
    created = 0
    position = WkOnboardingTask.where(:user_id => employee.id).maximum(:position).to_i
    template.task_rows.each do |row|
      title = row['title'].to_s
      next if title.empty?
      position += 1
      due = row['due_days'].to_s
      due_date = due.empty? ? nil : (reference_date.to_date + due.to_i)
      task = WkOnboardingTask.new(:user_id => employee.id, :name => title, :category => row['kind'].presence,
                                  :status => 'pending', :position => position, :due_date => due_date,
                                  :owner => row['assigned_to'].presence,
                                  :notes => row['description'].presence, :created_by_user_id => created_by_user_id)
      created += 1 if task.save
    end
    created
  end
end
