# Background holiday change: approved leave in the period is recalculated and
# people are notified. Failed entries are retried.
class WkHolidayChangeLog < ApplicationRecord
  STATUSES = %w[queued done failed].freeze

  belongs_to :holiday_calendar, :class_name => 'WkHolidayCalendar', :optional => true
  belongs_to :user, :optional => true

  validates_inclusion_of :status, :in => STATUSES

  scope :recent, -> { order(:queued_at => :desc, :id => :desc) }
end
