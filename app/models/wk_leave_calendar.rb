class WkLeaveCalendar < ApplicationRecord
  validates_presence_of :name

  def working_day_numbers
    working_days.to_s.split(',').reject(&:blank?).map(&:to_i)
  end

  def location_id_list
    location_ids.to_s.split(',').reject(&:blank?).map(&:to_i)
  end

  # The working days as a reader-facing label ("Mon, Tue, Wed, Thu, Fri") — the
  # edit form already shows them that way, so the list must not show the raw
  # "1,2,3,4,5" from the column. date.abbr_day_names is Sunday-first: day 1 is
  # Monday, day 7 is Sunday.
  def working_day_label
    names = I18n.t('date.abbr_day_names')
    working_day_numbers.map { |number| names[number % 7] }.compact.join(', ')
  end
end
