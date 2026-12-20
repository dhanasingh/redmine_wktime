class WkHolidayGroupMember < ApplicationRecord
  belongs_to :holiday_group, :class_name => 'WkHolidayGroup'
  belongs_to :user

  validates_presence_of :holiday_group_id, :user_id

  def active_on?(date = Date.current)
    (start_date.nil? || start_date <= date) && (end_date.nil? || end_date >= date)
  end
end
