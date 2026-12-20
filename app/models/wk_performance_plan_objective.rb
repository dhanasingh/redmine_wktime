class WkPerformancePlanObjective < ApplicationRecord
  STATUSES = %w[open met not_met].freeze
  STATUS_LABELS = { 'open' => :label_wk_plan_objective_open, 'met' => :label_wk_plan_objective_met,
                    'not_met' => :label_wk_plan_objective_not_met }.freeze

  belongs_to :plan, :class_name => 'WkPerformancePlan', :foreign_key => 'plan_id'

  validates_inclusion_of :status, :in => STATUSES, :allow_blank => true

  scope :ordered, -> { order(:position, :id) }

  def status_label
    I18n.t(STATUS_LABELS[status.to_s] || :label_wk_plan_objective_open)
  end

  def self.status_options
    STATUSES.map { |s| [I18n.t(STATUS_LABELS[s]), s] }
  end
end
