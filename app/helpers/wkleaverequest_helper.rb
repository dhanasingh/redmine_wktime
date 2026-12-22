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

module WkleaverequestHelper
	include WktimeHelper

	def get_leave_type
		leaveType = Array.new
	    if getLeaveSettings.present?
			leaveTypeIDs = getLeaveSettings.map{ |entry| entry.split('|').first }
			leaveTypeIDs.delete(Setting.plugin_redmine_wktime['wktime_loss_of_pay'].split('|').first) if Setting.plugin_redmine_wktime['wktime_loss_of_pay'].present?
			leaveType = Issue.select(:id, :subject).where(id: leaveTypeIDs).collect{ |issue| [issue.subject, issue.id]}
		end
		leaveType
	end
	
	def wk_leave_type_setting(issue_id)
		@wk_leave_type_settings ||= {}
		@wk_leave_type_settings[issue_id.to_i] ||= WkLeaveTypeSetting.find_by(:issue_id => issue_id.to_i)
	end

	def wk_leave_type_visible?(entry)
		setting = wk_leave_type_setting(entry.leave_type_id)
		return true if setting.nil? || !setting.sensitive
		entry.user_id == User.current.id || isLeaveReqAdmin
	end

	def wk_leave_type_label(entry)
		wk_leave_type_visible?(entry) ? entry.leave_type&.subject : l(:label_wk_absence)
	end

	# Colour band of a leave type chip. The colour stored on the leave type
	# (wk_leave_type_settings.color) wins; a type without one falls back to its
	# name so the chip still carries a swatch.
	WK_LEAVE_TYPE_BANDS = WkLeaveTypeSetting::COLORS

	def wk_leave_type_colour(issue_id)
		setting = issue_id.present? ? wk_leave_type_setting(issue_id) : nil
		colour = setting&.color.to_s
		WK_LEAVE_TYPE_BANDS.include?(colour) ? colour : nil
	end

	def wk_leave_type_band(name, issue_id = nil)
		stored = wk_leave_type_colour(issue_id)
		return stored if stored.present?
		key = name.to_s.strip.downcase
		return 'blue' if key.include?('annual') || key.include?('privilege')
		return 'red' if key.include?('sick')
		return 'teal' if key.include?('casual')
		return 'slate' if key.include?('unpaid') || key.include?('loss of pay')
		WK_LEAVE_TYPE_BANDS[key.each_byte.sum % WK_LEAVE_TYPE_BANDS.size]
	end

	def wk_leave_type_chip(name, issue_id = nil)
		content_tag(:span, name, :class => "rhr-leave-type rhr-leave-type--#{wk_leave_type_band(name, issue_id)}")
	end

	# The rule line of a leave type in the scraped words:
	# "paid · with balance · half days · 1 days' notice".
	def leave_type_rules(setting)
		return '' if setting.nil?
		parts = [setting.is_paid ? l(:label_wk_rule_plain_paid) : l(:label_wk_rule_plain_unpaid)]
		parts << (setting.tracks_balance ? l(:label_wk_rule_with_balance) : l(:label_wk_rule_no_balance))
		parts << l(:label_wk_rule_plain_sensitive) if setting.sensitive
		parts << l(:label_wk_rule_half_days) if setting.allow_half_day
		notice = setting.min_notice_days.to_i
		parts << l(:label_wk_rule_notice_days, :count => notice) if notice.positive?
		parts.join(' · ')
	end

	def wk_leave_type_chip_for(entry)
		wk_leave_type_chip(wk_leave_type_label(entry), entry&.leave_type_id)
	end

	def wk_leave_self_cancel_allowed?(entry)
		return false if entry.blank?
		return false unless entry.user_id == User.current.id
		setting = wk_leave_type_setting(entry.leave_type_id)
		setting.present? && setting.allow_self_cancel_approved
	end

	def wk_leave_current_approver?(entry)
		WkLeaveApprovalEngine.can_decide?(entry, User.current)
	end

	def wk_leave_reason_visible?(entry)
		return true if entry.blank?
		setting = wk_leave_type_setting(entry.leave_type_id)
		return true if setting.nil? || !setting.sensitive
		entry.user_id == User.current.id || isLeaveReqAdmin
	end

	def wk_leave_reason_text(entry)
		return '' if entry.blank?
		wk_leave_reason_visible?(entry) ? entry.leave_reasons.to_s : l(:label_wk_absence)
	end

	def wk_leave_approval_rows(entry)
		return [] if entry.blank? || entry.id.blank?
		WkLeaveApproval.where(:leave_req_id => entry.id).order(:position => :asc).to_a
	end

	def getLeaveStatus
		{
			'N' => l(:label_new),
			'S' => l(:wk_status_submitted),
			'A' => l(:wk_status_approved),
			'C' => l(:wk_status_cancelled),
			'R' => l(:default_issue_status_rejected)
		}
	end

	def isLeaveReqAdmin
		validateERPPermission("A_ATTEND") || isSupervisor || isDelegatedApprover?(@leaveReqEntry)
	end

	def isDelegatedApprover?(entry)
		return false if entry.blank?
		WkLeaveDelegation.current.where(:deputy_id => User.current.id).any? do |d|
			d.scope == 'all' || entry.user.parent_id == d.approver_id
		end
	end

	def getButtonLabels
		buttonLabel = Hash.new
		isUser = @leaveReqEntry.try(:user_id) == User.current.id
		engine_active = @leaveReqEntry.present? && WkLeaveApprovalEngine.active_for?(@leaveReqEntry)
		case(@leaveReqStatus)
			when 'S'
				if engine_active
					if wk_leave_current_approver?(@leaveReqEntry)
						buttonLabel['A'] = 'button_wk_approve'
						buttonLabel['R'] = 'button_wk_reject'
					elsif isUser
						buttonLabel['N'] = 'button_wk_unsubmit'
						buttonLabel['C'] = 'button_cancel_leave'
					end
				elsif (isLeaveReqAdmin && !isUser)
					buttonLabel['A'] = 'button_wk_approve'
					buttonLabel['R'] = 'button_wk_reject'
				else
					buttonLabel['N'] = 'button_wk_unsubmit'
					buttonLabel['C'] = 'button_cancel_leave'
				end
			when 'A'
				buttonLabel['S'] = 'button_wk_unapprove' if (isLeaveReqAdmin && !isUser)
				buttonLabel['C'] = 'button_cancel_leave' if (isUser && wk_leave_self_cancel_allowed?(@leaveReqEntry))
			when 'N'
				if isUser
					buttonLabel['S'] = 'button_submit'
					buttonLabel['C'] = 'button_cancel_leave'
				end	
			when 'R'
				if isUser
					buttonLabel['S'] = 'button_submit'
					buttonLabel['C'] = 'button_cancel_leave'
				end
			when ''
				buttonLabel['S'] = 'label_wk_submit_request'
		end
		buttonLabel
	end

	def getLeaveHours(userId)
		available_hours = 0
		leave_available = []
		get_leave_type.each do |subject, issue_id|
			userHours = WkUserLeave.leaveAvailableHours(issue_id, userId).first
			available_hours = userHours.balance.to_f + userHours.accrual.to_f - userHours.used.to_f  if userHours.present?
			leave_available << { issue_id => available_hours}
		end
		leave_available
	end

  def get_status_date(leaveReq, status)
    status_date = leaveReq.wkstatus.where(status: status).order(status_date: :desc).first&.status_date
  end
	# Days of a request for the approval card: whole days without a trailing .0.
	# True when the request marks a half day on the given date: the calendar
	# cell then shows ½.
	def half_day_cell?(entry, date)
		return false unless entry.respond_to?(:half_day)
		return false if entry.half_day.blank?
		entry.start_date.to_date == date.to_date
	end

	def wk_leave_days_text(entry)
		days = WkLeaveRule.request_days(entry).to_f
		days == days.to_i ? days.to_i.to_s : days.to_s
	end

end
