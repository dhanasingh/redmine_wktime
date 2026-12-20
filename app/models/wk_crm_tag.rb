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

# A CRM tag. A tag is a plain name shared by every record it is attached to
# (leads, accounts, contacts, opportunities) through WkCrmTagging.
class WkCrmTag < ApplicationRecord
  has_many :crm_taggings, :class_name => 'WkCrmTagging', :foreign_key => 'tag_id', :dependent => :destroy

  validates_presence_of :name

  # Names are compared case-insensitively, so a tag is looked up by its
  # lower-cased name. Blank names are rejected by the caller.
  def self.find_or_create_named(name)
    cleaned = name.to_s.strip
    return nil if cleaned.empty?
    existing = where('LOWER(name) = ?', cleaned.downcase).first
    existing || create(:name => cleaned)
  end
end
