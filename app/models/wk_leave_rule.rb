class WkLeaveRule
  DEFAULT_WORKING_DAYS = [1, 2, 3, 4, 5].freeze

  def self.violations(leave_req)
    errors = []
    setting = WkLeaveTypeSetting.find_by(:issue_id => leave_req.leave_type_id)
    return errors if setting.nil?
    return errors if leave_req.start_date.blank? || leave_req.end_date.blank?

    start_date = leave_req.start_date.to_date
    end_date = leave_req.end_date.to_date
    return errors if end_date < start_date

    if leave_req.respond_to?(:half_day) && leave_req.half_day.present?
      unless setting.allow_half_day
        errors << 'This leave type does not allow half-day requests.'
      end
      if start_date != end_date
        errors << 'A half-day request must start and end on the same day.'
      end
    end

    days = request_days(leave_req, setting)

    notice = setting.min_notice_days.to_i
    if notice > 0 && start_date < Date.current + notice
      errors << "This leave type needs at least #{notice} day(s) notice."
    end

    max_days = setting.max_consecutive_days.to_i
    if max_days > 0 && days > max_days
      errors << "This leave type allows at most #{max_days} day(s) per request (requested #{days})."
    end

    if setting.requires_reason && leave_req.leave_reasons.blank?
      errors << 'A reason is required for this leave type.'
    end

    if setting.tracks_balance
      errors.concat(balance_errors(leave_req.user_id, leave_req.leave_type_id, start_date, days))
    end

    errors
  end

  MORNING_VALUES = %w[am morning first_half first-half].freeze
  AFTERNOON_VALUES = %w[pm afternoon second_half second-half].freeze

  def self.morning_values
    MORNING_VALUES
  end

  def self.afternoon_values
    AFTERNOON_VALUES
  end

  def self.request_days(leave_req, setting = nil)
    return 0.0 if leave_req.start_date.blank? || leave_req.end_date.blank?
    if leave_req.respond_to?(:half_day) && leave_req.half_day.present?
      return 0.5
    end
    count_non_working = setting.present? ? setting.count_non_working_days : false
    start_date = leave_req.start_date.to_date
    end_date = leave_req.end_date.to_date
    days = count_days(leave_req.user_id, start_date, end_date, count_non_working)
    days - portion_days(leave_req, start_date, end_date, count_non_working)
  end

  # Days taken off the edge of a request: a first day that starts in the
  # afternoon (start_portion) and a last day that ends at midday (end_portion)
  # each cost half a day when that day is a working day.
  def self.portion_days(leave_req, start_date, end_date, count_non_working)
    start_portion = leave_req.respond_to?(:start_portion) ? leave_req.start_portion.to_s : ''
    end_portion = leave_req.respond_to?(:end_portion) ? leave_req.end_portion.to_s : ''
    return 0.0 if start_portion.empty? && end_portion.empty?
    return 0.5 if start_date == end_date
    deducted = 0.0
    if AFTERNOON_VALUES.include?(start_portion) && (count_non_working || working_date?(leave_req.user_id, start_date))
      deducted += 0.5
    end
    if MORNING_VALUES.include?(end_portion) && (count_non_working || working_date?(leave_req.user_id, end_date))
      deducted += 0.5
    end
    deducted
  end

  def self.count_days(user_id, start_date, end_date, count_non_working)
    return (end_date - start_date).to_i + 1 if count_non_working
    (start_date..end_date).count { |d| working_date?(user_id, d) }
  end

  def self.working_date?(user_id, date)
    working_days_for(user_id, date).include?(date.cwday) && !public_holiday_dates(user_id, date, date).any?
  end

  # Public holidays that apply to an employee: the location matched holidays,
  # narrowed by the holiday calendar assigned to the employee (when one is
  # assigned), minus optional holidays the employee did not select, plus the
  # per-employee overrides in force for the range.
  def self.public_holiday_dates(user_id, from, to)
    wk_user = WkUser.find_by(:user_id => user_id)
    location_id = wk_user&.location_id
    scope = WkPublicHoliday.where(:holiday_date => from..to)
    scope = scope.where('location_id IS NULL OR location_id = ?', location_id) if location_id.present?
    holidays = scope.to_a

    user = User.find_by(:id => user_id)
    calendar = user.present? && from.year == to.year ? WkHolidayCalendar.for_user(user, from.year) : nil
    if calendar.present? && calendar.location_id_list.any?
      allowed = calendar.location_id_list
      holidays = holidays.select { |h| h.location_id.nil? || allowed.include?(h.location_id.to_i) }
    end

    selected_ids = WkHolidaySelection.where(:user_id => user_id, :state => 'selected',
                                            :year => from.year..to.year).pluck(:holiday_id)
    holidays = holidays.reject { |h| h.is_optional && !selected_ids.include?(h.id) }

    dates = holidays.map { |h| h.holiday_date.to_date }
    WkHolidayOverride.between(from, to).where(:user_id => user_id).each do |override|
      day = override.override_date.to_date
      if override.state == 'workday'
        dates.delete(day)
      elsif !dates.include?(day)
        dates << day
      end
    end
    dates.uniq
  end

  def self.working_days_for(user_id, date = Date.current)
    assigned = WkEmployeeWorkCalendar.for_user_on(user_id, date)
    if assigned.present? && assigned.leave_calendar.present?
      days = assigned.leave_calendar.working_day_numbers
      return days.empty? ? DEFAULT_WORKING_DAYS : days
    end
    wk_user = WkUser.find_by(:user_id => user_id)
    calendar = nil
    if wk_user.present? && wk_user.location_id.present?
      calendar = WkLeaveCalendar.where(:active => true).detect { |c| c.location_id_list.include?(wk_user.location_id) }
    end
    calendar ||= WkLeaveCalendar.where(:active => true).order(:id).first
    return DEFAULT_WORKING_DAYS if calendar.nil?
    days = calendar.working_day_numbers
    days.empty? ? DEFAULT_WORKING_DAYS : days
  end

  def self.balance_errors(user_id, leave_type_id, on_date, days)
    errors = []
    policy = policy_for(user_id, leave_type_id, on_date)
    return errors if policy.nil?

    available = available_balance(user_id, leave_type_id)
    limit = policy.allow_negative ? policy.negative_limit.to_f : 0.0
    if available - days < -limit
      if policy.allow_negative
        errors << "Balance too low: available #{available}, negative limit #{limit}, requested #{days}."
      else
        errors << "Insufficient balance: available #{available}, requested #{days}."
      end
    end
    errors
  end

  def self.policy_for(user_id, leave_type_id, on_date)
    policies = WkLeavePolicy.active_on(on_date).ordered.where(:leave_type_id => [nil, leave_type_id]).to_a
    wk_user = WkUser.find_by(:user_id => user_id)
    policies.detect { |p| eligible?(p, wk_user, on_date) }
  end

  def self.eligible?(policy, wk_user, on_date)
    return false if wk_user.nil?
    types = policy.employment_type_list
    return false if types.any? && !types.include?(wk_user.employment_type)
    locations = policy.location_id_list
    return false if locations.any? && !locations.include?(wk_user.location_id)
    departments = policy.department_id_list
    return false if departments.any? && !departments.include?(wk_user.department_id)
    if policy.min_service_days.to_i > 0 && wk_user.join_date.present?
      return false if (on_date - wk_user.join_date.to_date).to_i < policy.min_service_days.to_i
    end
    true
  end

  def self.available_balance(user_id, leave_type_id)
    latest = WkUserLeave.where(:user_id => user_id, :issue_id => leave_type_id).maximum(:accrual_on)
    return 0.0 if latest.nil?
    rows = WkUserLeave.where(:user_id => user_id, :issue_id => leave_type_id, :accrual_on => latest)
    rows.sum { |r| r.balance.to_f + r.accrual.to_f - r.used.to_f }
  end
end
