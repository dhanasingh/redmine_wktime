# HR group (for example shift workers) that holidays and holiday calendars can
# target. Membership carries start and end dates.
class WkHolidayGroup < ApplicationRecord
  has_many :members, :class_name => 'WkHolidayGroupMember', :foreign_key => 'holiday_group_id', :dependent => :destroy

  validates_presence_of :name, :code
  validates_uniqueness_of :code

  scope :active, -> { where(:active => true) }

  # Members whose start/end window covers `date` (open ends allowed).
  def current_members(date = Date.current)
    members.includes(:user).select { |m| m.active_on?(date) }
  end
end
