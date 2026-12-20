class WkEmployeeWorkCalendar < ApplicationRecord
  belongs_to :user
  belongs_to :leave_calendar, :class_name => 'WkLeaveCalendar'

  validates_presence_of :user_id, :leave_calendar_id
  validates_uniqueness_of :user_id, :scope => [:leave_calendar_id, :effective_from]

  def self.for_user_on(user_id, date = Date.current)
    where(:user_id => user_id).order(:effective_from => :desc, :id => :desc).to_a.detect do |row|
      (row.effective_from.nil? || row.effective_from <= date) && (row.effective_to.nil? || row.effective_to >= date)
    end
  end
end
