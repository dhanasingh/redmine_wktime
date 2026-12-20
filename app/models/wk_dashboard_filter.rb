# The "Save as my filters" of a dashboard: one stored filter set per user and dashboard.
class WkDashboardFilter < ApplicationRecord
  KEYS = %w[period from to department_id location_id].freeze

  validates_presence_of :user_id, :dashboard

  def self.stored(user_id, dashboard)
    row = find_by(:user_id => user_id, :dashboard => dashboard.to_s)
    return {} if row.nil?
    row.filter_hash
  end

  def self.store(user_id, dashboard, values)
    row = find_or_initialize_by(:user_id => user_id, :dashboard => dashboard.to_s)
    row.filters = values.stringify_keys.slice(*KEYS).reject { |_, v| v.to_s.empty? }.to_json
    row.save
    row
  end

  def filter_hash
    parsed = JSON.parse(filters.to_s.presence || '{}')
    parsed.is_a?(Hash) ? parsed : {}
  rescue JSON::ParserError
    {}
  end
end
