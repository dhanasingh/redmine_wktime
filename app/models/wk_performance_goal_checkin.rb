class WkPerformanceGoalCheckin < ApplicationRecord
  STATUSES = %w[on_track at_risk off_track done cancelled].freeze
  STATUS_LABELS = { 'on_track' => :label_wk_goal_status_active, 'at_risk' => :label_wk_goal_status_at_risk,
                    'off_track' => :label_wk_goal_status_off_track, 'done' => :label_wk_goal_status_achieved,
                    'cancelled' => :label_wk_goal_status_cancelled }.freeze
  belongs_to :goal, :class_name => 'WkPerformanceGoal', :foreign_key => 'goal_id'
  belongs_to :user, :optional => true
  validates_presence_of :goal_id
  scope :recent, -> { order(:created_at => :desc) }

  def status_label
    I18n.t(STATUS_LABELS[status.to_s] || :label_wk_goal_status_active)
  end

  def self.status_options
    STATUSES.map { |s| [I18n.t(STATUS_LABELS[s]), s] }
  end
end
