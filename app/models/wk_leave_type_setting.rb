class WkLeaveTypeSetting < ApplicationRecord
  # The bands defined in assets/stylesheets/rhr/rhr_leave.css; a stored
  # colour that is not one of these draws no swatch.
  COLORS = %w[blue green teal amber orange red violet slate].freeze
  STATUSES = %w[active inactive].freeze

  belongs_to :issue

  validates_inclusion_of :color, :in => COLORS, :allow_blank => true
  validates_inclusion_of :status, :in => STATUSES

  def self.for(issue_id)
    find_by(:issue_id => issue_id) || new(:issue_id => issue_id)
  end
end
