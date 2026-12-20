class WkPerformanceGoal < ApplicationRecord
  SCOPES = %w[employee team department company].freeze
  STATUSES = %w[active achieved missed cancelled].freeze
  MEASUREMENT_METHODS = %w[progress number percentage currency yes_no].freeze
  MEASUREMENT_LABELS = { 'progress' => :label_wk_goal_measure_progress, 'number' => :label_wk_goal_measure_number,
                         'percentage' => :label_wk_goal_measure_percentage, 'currency' => :label_wk_goal_measure_currency,
                         'yes_no' => :label_wk_goal_measure_yes_no }.freeze

  belongs_to :employee, :class_name => 'User', :foreign_key => 'employee_id'
  belongs_to :department, :class_name => 'WkCrmEnumeration', :foreign_key => 'department_id', :optional => true
  belongs_to :cycle, :class_name => 'WkPerformanceCycle', :foreign_key => 'cycle_id', :optional => true
  belongs_to :parent_goal, :class_name => 'WkPerformanceGoal', :foreign_key => 'parent_goal_id', :optional => true
  has_many :checkins, :class_name => 'WkPerformanceGoalCheckin', :foreign_key => 'goal_id', :dependent => :destroy

  validates_presence_of :employee_id, :title
  validates_inclusion_of :goal_scope, :in => SCOPES
  validates_inclusion_of :status, :in => STATUSES
  scope :active, -> { where(:status => 'active') }
  scope :recent, -> { order(:period_end => :desc, :id => :desc) }

  def status_label
    I18n.t(WkDashboardMetrics::GOAL_STATUS_LABELS[status.to_s] || :label_wk_goal_status_active)
  end

  def scope_label
    I18n.t(:"label_wk_goal_scope_#{goal_scope.presence || 'employee'}")
  end

  def measurement_label
    I18n.t(MEASUREMENT_LABELS[measurement_method.to_s] || :label_wk_goal_measure_progress)
  end

  def self.measurement_options
    MEASUREMENT_METHODS.map { |m| [I18n.t(MEASUREMENT_LABELS[m]), m] }
  end

  def self.scope_options
    SCOPES.map { |s| [I18n.t(:"label_wk_goal_scope_#{s}"), s] }
  end

  # A parent goal takes the weighted average of its children progress (weighted
  # by each child weightage; a plain average when no child carries a weightage),
  # capped to 0-100.
  def self.rollup_parent!(parent_id)
    parent = find_by(:id => parent_id)
    return nil if parent.nil?
    children = where(:parent_goal_id => parent.id).pluck(:progress, :weightage)
    return parent if children.empty?
    weights = children.map { |_, weightage| weightage.to_f }
    total_weight = weights.sum
    value =
      if total_weight > 0
        children.sum { |progress, weightage| progress.to_f * weightage.to_f } / total_weight
      else
        children.sum { |progress, _| progress.to_f } / children.size
      end
    value = 100.0 if value > 100
    value = 0.0 if value < 0
    parent.update_column(:progress, value.round(2))
    rollup_parent!(parent.parent_goal_id) if parent.parent_goal_id.present?
    parent
  end
end
