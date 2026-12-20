class WkAttendancePolicy < ApplicationRecord
  STATUSES = %w[active inactive].freeze
  validates_presence_of :name
  validates_inclusion_of :status, :in => STATUSES

  scope :active, -> { where(:status => 'active') }

  def location_id_list
    location_ids.to_s.split(',').reject(&:blank?).map(&:to_i)
  end

  # A policy without locations applies everywhere; otherwise the employee
  # location has to be listed.
  def applies_to?(user)
    ids = location_id_list
    return true if ids.empty?
    loc_id = WkUser.where(:user_id => user.id).pluck(:location_id).first
    loc_id.present? && ids.include?(loc_id.to_i)
  end

  def self.resolve_for(user)
    return nil if user.nil?
    active.order(:id).to_a.detect { |policy| policy.applies_to?(user) }
  end

  # Minutes the punch started after the scheduled shift start, nil when the
  # employee has no shift scheduled for that day.
  def self.scheduled_start(user_id, date)
    schedule = WkShiftSchedule.where(:user_id => user_id, :schedule_date => date).order(:id).first
    shift = schedule.present? ? WkShift.find_by(:id => schedule.shift_id) : nil
    return nil if shift.nil? || shift.start_time.nil?
    Time.zone.local(date.year, date.month, date.day, shift.start_time.hour, shift.start_time.min, shift.start_time.sec)
  end

  def self.late_minutes(user_id, date, start_time)
    scheduled = scheduled_start(user_id, date)
    return nil if scheduled.nil? || start_time.nil?
    minutes = ((start_time - scheduled) / 60.0).floor
    minutes.positive? ? minutes : 0
  end

  # Closes punches that were never clocked out, one policy at a time.
  def self.close_stale_entries(now = Time.current)
    closed = 0
    WkAttendance.where(:end_time => nil).where.not(:start_time => nil).find_each do |entry|
      user = User.where(:id => entry.user_id).first
      policy = resolve_for(user)
      hours = policy.present? ? policy.auto_close_hours.to_f : 0.0
      next if hours <= 0
      close_at = entry.start_time + hours.hours
      next if close_at > now
      entry.update_columns(:end_time => close_at, :hours => hours)
      closed += 1
    end
    closed
  end
end
