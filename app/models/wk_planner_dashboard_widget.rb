class WkPlannerDashboardWidget < ApplicationRecord
  WIDGET_KEYS = %w[team_capacity overbooked_resources resource_utilization upcoming_leave workload_trend
                   resource_forecast project_allocation utilization_heatmap unassigned_capacity
                   booking_summary expiring_allocations].freeze
  DEFAULT_KEYS = %w[team_capacity overbooked_resources resource_utilization upcoming_leave workload_trend
                    resource_forecast project_allocation utilization_heatmap].freeze

  belongs_to :user

  validates_presence_of :user_id, :widget_key
  validates_inclusion_of :widget_key, :in => WIDGET_KEYS
  validates_uniqueness_of :widget_key, :scope => :user_id

  scope :ordered, -> { order(:position, :id) }

  # The widget keys a user has chosen; the eight default widgets apply until the
  # user saves a selection. A saved selection always holds at least one widget,
  # so an empty row set unambiguously means "never saved".
  def self.for_user(user_id)
    rows = where(:user_id => user_id).ordered.to_a
    rows.empty? ? DEFAULT_KEYS.dup : rows.map(&:widget_key)
  end

  def self.replace_for(user_id, keys)
    valid = Array(keys).map(&:to_s).select { |key| WIDGET_KEYS.include?(key) }.uniq
    where(:user_id => user_id).delete_all
    valid.each_with_index do |key, index|
      create(:user_id => user_id, :widget_key => key, :position => index + 1)
    end
    valid
  end
end
