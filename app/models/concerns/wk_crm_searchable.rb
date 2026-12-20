# ERPmine - ERP for service industry
# Copyright (C) 2011-  Adhi software pvt ltd
#
# This program is free software; you can redistribute it and/or
# modify it under the terms of the GNU General Public License
# as published by the Free Software Foundation; either version 2
# of the License, or (at your option) any later version.
#
# This program is distributed in the hope that it will be useful,
# but WITHOUT ANY WARRANTY; without even the implied warranty of
# MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
# GNU General Public License for more details.
#
# You should have received a copy of the GNU General Public License
# along with this program; if not, write to the Free Software
# Foundation, Inc., 51 Franklin Street, Fifth Floor, Boston, MA  02110-1301, USA.

# Redmine search and activity feed access for the CRM entities.
#
# CRM access is granted through the ERPmine group permissions (A_CRM_PRVLG /
# B_CRM_PRVLG), not through Redmine roles, so the visibility check is a class
# method the core code calls through its `visible(user, options)` hook instead
# of a :permission option (which would test Redmine role permissions).
module WkCrmSearchable
  extend ActiveSupport::Concern

  class_methods do
    def crm_readable_by?(user)
      return false if user.nil?
      group_ids = user.groups.map(&:id)
      return false if group_ids.empty?
      permission_ids = WkGroupPermission.where(:group_id => group_ids).pluck(:permission_id).uniq
      return false if permission_ids.empty?
      WkPermission.where(:id => permission_ids, :short_name => ['A_CRM_PRVLG', 'B_CRM_PRVLG']).exists?
    end

    def visible(user, _options = {})
      crm_readable_by?(user) ? all : none
    end
  end
end
