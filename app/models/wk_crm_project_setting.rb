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

# Per-project CRM switches. A setting that has no row for the project uses the
# default given in FEATURES (every feature is on unless a project turns it off).
class WkCrmProjectSetting < ApplicationRecord
  FEATURES = {
    'tags' => true,
    'reminders' => true,
    'import' => true,
    'duplicates' => true
  }.freeze

  validates_presence_of :project_id, :name
  validates_uniqueness_of :name, :scope => :project_id

  def self.enabled?(project_id, name)
    return FEATURES.fetch(name.to_s, true) if project_id.blank?
    row = find_by(:project_id => project_id.to_i, :name => name.to_s)
    return FEATURES.fetch(name.to_s, true) if row.nil?
    row.value.to_s != '0'
  end

  def self.set(project_id, name, value)
    row = find_or_initialize_by(:project_id => project_id.to_i, :name => name.to_s)
    row.value = (value == true || value.to_s == '1') ? '1' : '0'
    row.save
    row
  end

  # The settings of one project keyed by feature name, defaults filled in.
  def self.for_project(project_id)
    stored = project_id.blank? ? {} : where(:project_id => project_id.to_i).pluck(:name, :value).to_h
    FEATURES.keys.each_with_object({}) do |name, acc|
      acc[name] = stored.key?(name) ? stored[name].to_s != '0' : FEATURES[name]
    end
  end
end
