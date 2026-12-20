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

# A saved CRM list filter. The filters are the same hash the list controller
# keeps in session[controller_name], so applying a query is a session write.
class WkCrmQuery < ApplicationRecord
  TARGETS = %w[wklead wkopportunity wkcrmcontact wkcrmaccount].freeze

  belongs_to :user

  validates_presence_of :user_id, :target, :name
  validates_inclusion_of :target, :in => TARGETS
  validates_uniqueness_of :name, :scope => [:user_id, :target]

  scope :for_target, ->(target) { where(:target => target.to_s) }
  scope :visible_to, ->(user) { where('user_id = ? OR is_shared = ?', user.id, true) }

  def filters_hash
    return {} if filters.blank?
    parsed = JSON.parse(filters)
    parsed.is_a?(Hash) ? parsed : {}
  rescue JSON::ParserError
    {}
  end

  def self.save_filters(user_id, target, name, filter_hash, shared)
    create(:user_id => user_id, :target => target, :name => name,
           :filters => (filter_hash || {}).to_json, :is_shared => shared)
  end
end
