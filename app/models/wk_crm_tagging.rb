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

# Attaches one WkCrmTag to one CRM record.
class WkCrmTagging < ApplicationRecord
  TAGGABLE_TYPES = %w[WkCrmContact WkAccount WkLead WkOpportunity].freeze

  belongs_to :tag, :class_name => 'WkCrmTag'
  belongs_to :taggable, :polymorphic => true

  validates_presence_of :tag_id, :taggable_type, :taggable_id
  validates_inclusion_of :taggable_type, :in => TAGGABLE_TYPES
  validates_uniqueness_of :tag_id, :scope => [:taggable_type, :taggable_id]
end
