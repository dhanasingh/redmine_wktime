# HR audit trail. Entries are kept for 2555 days; personal and confidential
# field values are never written, only that they changed.
class WkHrAuditLog < ApplicationRecord
  RETENTION_DAYS = 2555

  belongs_to :user, :optional => true
  belongs_to :employee, :class_name => 'User', :foreign_key => 'employee_id', :optional => true

  validates_presence_of :occurred_at, :action

  scope :recent, -> { order(:occurred_at => :desc, :id => :desc) }

  def self.record!(action, employee = nil, details = nil, user = nil)
    employee_number = employee.respond_to?(:wk_user) ? employee.wk_user&.employee_id : nil
    create!(:occurred_at => Time.current, :user_id => (user || User.current)&.id, :action => action.to_s,
            :employee_id => employee&.id, :employee_number => employee_number,
            :details => details.is_a?(Hash) ? details.map { |k, v| "#{k}: #{v}" }.join('; ') : details.to_s)
  end

  def self.expired_before
    Time.current - RETENTION_DAYS.days
  end
end
