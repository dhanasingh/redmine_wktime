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

# Gives a CRM record (contact, account, lead, opportunity) its tags.
module WkCrmTaggable
  def self.included(base)
    base.has_many :crm_taggings, :as => :taggable, :class_name => 'WkCrmTagging', :dependent => :destroy
    base.has_many :crm_tags, :through => :crm_taggings, :source => :tag
    base.scope :tagged_with, ->(name) {
      joins(:crm_tags).where('LOWER(wk_crm_tags.name) = ?', name.to_s.strip.downcase)
    }
  end

  # Adds a tag by name and returns the tagging, or nil when the name is blank.
  def add_tag(name, user = nil)
    tag = WkCrmTag.find_or_create_named(name)
    return nil if tag.nil?
    crm_taggings.find_or_create_by(:tag_id => tag.id) do |tagging|
      tagging.created_by_user_id = user&.id
    end
  end

  def tag_names
    crm_tags.order(:name).pluck(:name)
  end
end
