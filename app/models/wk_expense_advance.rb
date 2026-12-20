class WkExpenseAdvance < ApplicationRecord
  STATUSES = %w[requested approved paid settled rejected].freeze
  belongs_to :user
  validates_presence_of :user_id
  validates_inclusion_of :status, :in => STATUSES
  scope :recent, -> { order(:needed_on => :desc, :id => :desc) }
end
