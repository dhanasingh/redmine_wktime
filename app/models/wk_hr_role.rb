# An HR access role: a named set of HR permissions, separate from Redmine's
# project roles.
class WkHrRole < ApplicationRecord
  has_many :assignments, :class_name => 'WkHrRoleAssignment', :foreign_key => 'role_id', :dependent => :destroy

  validates_presence_of :name
  validates_uniqueness_of :name
  validates_inclusion_of :default_dashboard, :in => WkDashboardLayout::DASHBOARDS, :allow_blank => true

  # The permissions a role grants, one line per permission.
  def permission_list
    permissions.to_s.split("\n").map(&:strip).reject(&:empty?)
  end

  def grants?(permission)
    permission_list.include?(permission.to_s)
  end
end
