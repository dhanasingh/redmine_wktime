# A timesheet period an employee submits for approval, listing worked hours
# against the scheduled hours of the period.
class WkTimesheetRequest < ApplicationRecord
  STATES = %w[pending approved rejected withdrawn reopened].freeze

  belongs_to :user
  belongs_to :decided_by, :class_name => 'User', :foreign_key => 'decided_by_user_id', :optional => true

  validates_presence_of :user_id, :from_date, :to_date
  validates_inclusion_of :state, :in => STATES
  validate :period_is_ordered

  scope :recent, -> { order(:from_date => :desc, :id => :desc) }

  def period_is_ordered
    return if from_date.nil? || to_date.nil?
    errors.add(:to_date, 'must be on or after the start date') if to_date < from_date
  end

  # Hours the employee actually worked in the period.
  def worked_hours
    WkAttendance.where(:user_id => user_id,
                       :start_time => from_date.beginning_of_day..to_date.end_of_day).to_a
                .sum { |p| p.hours.to_f }
  end

  # Hours the employee was scheduled for in the period.
  def expected_hours
    schedules = WkShiftSchedule.where(:user_id => user_id, :schedule_date => from_date..to_date).to_a
    schedules.sum do |schedule|
      shift = WkShift.find_by(:id => schedule.shift_id)
      next 0.0 if shift.nil? || shift.start_time.nil? || shift.end_time.nil?
      seconds = shift.end_time.seconds_since_midnight - shift.start_time.seconds_since_midnight
      seconds += 86_400 if seconds <= 0
      seconds / 3600.0
    end
  end

  def self.format_hours(hours)
    total = (hours.to_f * 60).round
    sign = total.negative? ? '-' : ''
    total = total.abs
    "#{sign}#{'%d:%02d' % [total / 60, total % 60]}"
  end
end
