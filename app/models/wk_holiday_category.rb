class WkHolidayCategory < ApplicationRecord
  # The colour bands defined in assets/stylesheets/rhr/rhr_holidays.css; a stored
  # colour outside them draws no swatch.
  BANDS = %w[blue green teal amber orange red violet slate].freeze

  validates_presence_of :name
end
