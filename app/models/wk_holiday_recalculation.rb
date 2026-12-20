# An approved leave request whose dates fall on a holiday that changed after
# the approval. Applying recalculates the balance; dismissing keeps the request.
class WkHolidayRecalculation < ApplicationRecord
  STATUSES = %w[pending applied dismissed].freeze

  belongs_to :user, :optional => true

  validates_inclusion_of :status, :in => STATUSES

  scope :pending, -> { where(:status => 'pending') }
  scope :recent_decisions, -> { where.not(:status => 'pending').order(:decided_at => :desc).limit(20) }
end
