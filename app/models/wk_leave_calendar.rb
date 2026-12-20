class WkLeaveCalendar < ApplicationRecord
  validates_presence_of :name

  def working_day_numbers
    working_days.to_s.split(',').reject(&:blank?).map(&:to_i)
  end

  def location_id_list
    location_ids.to_s.split(',').reject(&:blank?).map(&:to_i)
  end
end
