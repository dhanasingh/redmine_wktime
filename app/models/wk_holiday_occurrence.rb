class WkHolidayOccurrence < ApplicationRecord
  STATUSES = %w[active cancelled].freeze

  belongs_to :holiday, :class_name => 'WkPublicHoliday', :foreign_key => 'holiday_id'

  validates_presence_of :holiday_id

  before_save :set_year

  def date_range
    return start_on if end_on.blank? || end_on == start_on
    "#{start_on.strftime('%d/%m/%Y')} – #{end_on.strftime('%d/%m/%Y')}"
  end

  def display_name
    name.presence || holiday&.description
  end

  private

  def set_year
    self.year = start_on.year if start_on.present?
  end
end
