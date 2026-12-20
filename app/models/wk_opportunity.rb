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

class WkOpportunity < ApplicationRecord
  include WkCrmSearchable
  include WkCrmTaggable

  acts_as_customizable

  acts_as_event :title => :name,
                :description => :description,
                :url => Proc.new { |o| { :controller => 'wkopportunity', :action => 'edit', :id => o.id } },
                :datetime => :updated_at,
                :type => 'quote-filled'

  acts_as_searchable :columns => ['wk_opportunities.name', 'wk_opportunities.description',
                                  'wk_opportunities.next_step'],
                     :date_column => 'wk_opportunities.updated_at',
                     :project_key => 'NULL'

  acts_as_activity_provider :type => 'wk_opportunities',
                            :timestamp => 'wk_opportunities.updated_at',
                            :author_key => :updated_by_user_id

  belongs_to :parent, :polymorphic => true
  belongs_to :assigned_user, :class_name => 'User'
  has_many :activities, as: :parent, class_name: 'WkCrmActivity', :dependent => :destroy
  has_many :crm_notes, as: :noteable, class_name: 'WkCrmNote', :dependent => :destroy
  validates_presence_of :name, :amount
  has_many :notifications, as: :source, class_name: "WkUserNotification", :dependent => :destroy
  has_many :wkstatus, -> { where(status_for_type: 'WkOpportunity')}, foreign_key: "status_for_id", class_name: "WkStatus", :dependent => :destroy
  accepts_nested_attributes_for :wkstatus, allow_destroy: true

  def self.opportunity_notification(oppEntry)
    opportunityHelper = Object.new.extend(WkopportunityHelper)
    salestagehash = opportunityHelper.getSaleStageHash
    status = opportunityHelper.get_sales_stage(oppEntry)
    statusName = salestagehash[status].present? ? salestagehash[status] : ""
    emailNotes = "Opportunity : " + oppEntry.name + " status has been changed to " + statusName + "\n\n" + l(:label_redmine_administrator)
		subject = l(:label_opportunity) + " " + l(:label_notification)
    userId = (WkPermission.permissionUser('B_CRM_PRVLG') + WkPermission.permissionUser('A_CRM_PRVLG')).uniq
    WkNotification.notification(userId, emailNotes, subject, oppEntry, 'opportunityStatusChanged')
  end
end
