class WkPerformancePlanCheckpoint < ApplicationRecord
  belongs_to :plan, :class_name => 'WkPerformancePlan', :foreign_key => 'plan_id'

  scope :ordered, -> { order(:review_on, :id) }
end
