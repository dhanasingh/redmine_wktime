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

class Wktime < ApplicationRecord

include Redmine::SafeAttributes

  def self.status_from_entries(statuses)
    values = statuses.map(&:to_s).map { |status| status.blank? ? 'n' : status }.uniq
    return 'n' if values.empty?
    return values.first if values.one?
    return 'pr' if values.include?('r')
    return 'pa' if values.include?('a')
    return 'ps' if values.include?('s')

    'n'
  end

  belongs_to :user
  belongs_to :submitter, :class_name => 'User', :foreign_key => 'submitter_id'
  belongs_to :updater, :class_name => 'User', :foreign_key => 'statusupdater_id'

  acts_as_customizable

  after_save :set_webhook_action
  after_commit :trigger_webhook, on: [:create, :update]

  # attr_protected :user_id, :submitter_id, :statusupdater_id
  safe_attributes 'hours', 'notes', 'begin_date', 'status', 'submitted_on', 'statusupdate_on'

  validates_presence_of :user_id, :hours, :begin_date, :status
  validates_numericality_of :hours, :message => :invalid
  validates_length_of :notes, :maximum => 255, :allow_nil => true
  validate :validate_wktime

  def initialize(attributes=nil, *args)
    super
  end

  def validate_wktime
    errors.add :hours, :invalid if hours && (hours < 0 || hours >= 1000)
#    errors.add :user_id, :invalid if user.nil?
#	errors.add :submitter_id, :invalid if submitter.nil?
#    errors.add :statusupdater_id, :invalid if approver.nil?
  end

  def hours=(h)
    write_attribute :hours, (h.is_a?(String) ? (h.to_hours || h) : h)
  end

  def hours
    h = read_attribute(:hours)
    if h.is_a?(Float)
      h.round(2)
    else
      h
    end
  end

    def submitted_on=(date)
		super
		if submitted_on.is_a?(Time)
		  self.submitted_on = submitted_on.to_date
		end
	end

	def statusupdate_on=(date)
		super
		if statusupdate_on.is_a?(Time)
		  self.statusupdate_on = statusupdate_on.to_date
		end
	end

  def self.getUserGrp(userID)
    grp_id = User.joins("INNER JOIN groups_users ON users.id = user_id").where("groups_users.user_id = #{userID}").select("groups_users.user_id, groups_users.group_id")
    grp_id.pluck(:group_id)
  end

  def self.getAssignedIssues(user_id, groupIDs, project_id)
    issues = Issue.joins("INNER JOIN wk_issue_assignees ia on (ia.issue_id = issues.id and (ia.user_id = #{user_id} or ia.user_id in (#{groupIDs})))")
    issues = issues.where("ia.project_id=#{project_id}" + get_comp_con('ia')) if project_id.present?
    issues
  end

  def entries
    TimeEntry.where(user_id: user_id, spent_on: begin_date..(begin_date + 6.days))
  end

  def project_id
    entries.distinct.pluck(:project_id)
  end

  def project
    Project.where(id: project_id).to_a
  end

  def visible?(user = User.current)
    entries.all? { |entry| entry.visible?(user) }
  end

  def webhook_payload_api_template
    File.expand_path("../views/#{model_name.singular}/show.api.rsb", __dir__)
  end

  private

  def set_webhook_action
    @webhook_action = { 's' => 'submitted', 'a' => 'approved', 'r' => 'rejected' }[status] if saved_change_to_status?
  end

  def trigger_webhook
    Webhook.trigger(event_name(@webhook_action), self) if @webhook_action
    @webhook_action = nil
  end
end
