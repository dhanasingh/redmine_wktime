class WkLeaveTypeSetting < ApplicationRecord
  COLORS = %w[blue green amber red purple teal grey].freeze
  STATUSES = %w[active inactive].freeze

  belongs_to :issue

  validates_inclusion_of :color, :in => COLORS, :allow_blank => true
  validates_inclusion_of :status, :in => STATUSES

  def self.for(issue_id)
    find_by(:issue_id => issue_id) || new(:issue_id => issue_id)
  end
end
