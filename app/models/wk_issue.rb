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

class WkIssue < ApplicationRecord
  include Redmine::SafeAttributes
  belongs_to :project
  belongs_to :issue
  belongs_to :crm_contact, :class_name => 'WkCrmContact', :foreign_key => 'contact_id', :optional => true
  belongs_to :crm_account, :class_name => 'WkAccount', :foreign_key => 'account_id', :optional => true
  # attr_protected :others, :issue_id, :project_id

  safe_attributes 'project_id', 'issue_id', 'currency', 'rate', 'rate_per', 'min_points', 'max_points',
                  'contact_id', 'account_id'
end
