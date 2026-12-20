class WkPerformanceRecommendation < ApplicationRecord
  OUTCOMES = %w[none promotion increment bonus pip exit].freeze
  STATUSES = %w[draft submitted accepted rejected].freeze
  belongs_to :employee, :class_name => 'User', :foreign_key => 'employee_id'
  belongs_to :cycle, :class_name => 'WkPerformanceCycle', :foreign_key => 'cycle_id', :optional => true
  validates_presence_of :employee_id
  validates_inclusion_of :outcome, :in => OUTCOMES
  validates_inclusion_of :status, :in => STATUSES
end
