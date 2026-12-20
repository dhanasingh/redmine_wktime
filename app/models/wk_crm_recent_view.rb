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

# One row per (user, CRM record): the last time that user opened the record.
class WkCrmRecentView < ApplicationRecord
  VIEWABLE_TYPES = %w[WkCrmContact WkAccount WkLead WkOpportunity].freeze
  DEFAULT_LIMIT = 20

  belongs_to :user
  belongs_to :viewable, :polymorphic => true

  validates_presence_of :user_id, :viewable_type, :viewable_id, :viewed_at
  validates_inclusion_of :viewable_type, :in => VIEWABLE_TYPES

  scope :recent, -> { order(:viewed_at => :desc, :id => :desc) }

  # Upsert the view for this user and record. A nil user or record is ignored,
  # the same way an anonymous request would be.
  def self.record(user, viewable, at = Time.current)
    return nil if user.nil? || viewable.nil?
    return nil unless VIEWABLE_TYPES.include?(viewable.class.name)
    view = find_or_initialize_by(:user_id => user.id, :viewable_type => viewable.class.name,
                                 :viewable_id => viewable.id)
    view.viewed_at = at
    view.save
    view
  end

  def self.for_user(user, limit = DEFAULT_LIMIT)
    return none if user.nil?
    recent.where(:user_id => user.id).limit(limit)
  end
end
