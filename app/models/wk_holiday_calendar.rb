class WkHolidayCalendar < ApplicationRecord
  validates_presence_of :name, :year

  # Monday-first weekday labels of the working-week picker, from the locale.
  def self.day_names
    I18n.t('date.abbr_day_names').rotate(1)
  end

  def working_day_list
    list = working_days.to_s.split(',').reject(&:blank?).map(&:to_i)
    list = [0, 1, 2, 3, 4] if list.empty?
    list
  end

  # The seven day cells of the scraped week strip. Each cell carries the first
  # two letters of its weekday name.
  def working_day_labels
    self.class.day_names.map { |name| name[0, 2] }
  end

  def country_region_label
    [country_code, region_code].reject(&:blank?).join(' / ')
  end

  def optional_quota_label
    optional_holidays_per_year.blank? ? I18n.t(:label_wk_no_limit) : optional_holidays_per_year.to_s
  end

  def selection_deadline_label
    if selection_deadline_days.blank?
      I18n.t(:label_wk_until_day_before)
    else
      I18n.t(:label_wk_days_before_holiday, :days => selection_deadline_days)
    end
  end

  def managed_by_label
    managed_by.presence || I18n.t(:label_wk_organization_wide_hr)
  end

  def location_id_list
    location_ids.to_s.split(',').reject(&:blank?).map(&:to_i)
  end
  def holiday_count
    WkPublicHoliday.where(:holiday_date => Date.new(year, 1, 1)..Date.new(year, 12, 31)).count
  end

  # Holiday calendar in force for an employee in a given year: the first
  # active assignment that matches the employee, in assignment order.
  def self.for_user(user, year)
    return nil if user.nil?
    wk_user = WkUser.find_by(:user_id => user.id)
    return nil if wk_user.nil?
    assignments = WkHolidayAssignment.active.includes(:holiday_calendar).order(:id).to_a
    match = assignments.detect { |a| a.holiday_calendar.present? && a.holiday_calendar.year.to_i == year.to_i && a.applies_to?(wk_user) }
    match.present? ? match.holiday_calendar : nil
  end

  def holiday_dates(from, to)
    ids = location_id_list
    scope = WkPublicHoliday.where(:holiday_date => from..to)
    scope = scope.where('location_id IS NULL OR location_id IN (?)', ids) if ids.any?
    scope.pluck(:holiday_date).map(&:to_date)
  end
end
