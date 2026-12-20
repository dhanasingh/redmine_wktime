# Grants an HR role to a user or a group, for an optional validity window.
class WkHrRoleAssignment < ApplicationRecord
  # The scope values the scraped grant form offers, with their labels.
  SCOPES = %w[all department location].freeze
  SCOPE_LABELS = { 'all' => 'Whole organization', 'department' => 'Department', 'location' => 'Location' }.freeze

  belongs_to :role, :class_name => 'WkHrRole'
  belongs_to :user, :optional => true
  belongs_to :group, :optional => true

  validates_presence_of :role_id
  validates_inclusion_of :scope, :in => SCOPES

  scope :current, -> { where('(valid_from IS NULL OR valid_from <= ?) AND (valid_to IS NULL OR valid_to >= ?)', Date.current, Date.current) }

  def scope_label
    SCOPE_LABELS[scope] || scope
  end

  def valid_label
    return 'Always' if valid_from.nil? && valid_to.nil?
    "#{valid_from || '...'} – #{valid_to || '...'}"
  end

  def grantee_name
    user&.name || group&.name
  end
end
