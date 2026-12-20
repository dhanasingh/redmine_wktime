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

# Timeline entry on a CRM record (lead, account, contact, opportunity).
class WkCrmNote < ApplicationRecord
  NOTEABLE_TYPES = %w[WkCrmContact WkAccount WkLead WkOpportunity].freeze

  belongs_to :noteable, :polymorphic => true
  belongs_to :user

  validates_presence_of :note, :user_id, :noteable_type, :noteable_id
  validates_inclusion_of :noteable_type, :in => NOTEABLE_TYPES

  scope :recent, -> { order(:created_at => :desc, :id => :desc) }

  # A private note is only shown to its author and to a CRM administrator.
  def visible_to?(viewer, crm_admin)
    return true if crm_admin || !is_private
    user_id == viewer&.id
  end

  # The notes a viewer may read for a record.
  def self.visible_to(viewer, crm_admin)
    return all if crm_admin
    where('is_private = ? OR user_id = ?', false, viewer&.id.to_i)
  end
end
