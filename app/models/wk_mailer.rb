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

class WkMailer < ActionMailer::Base
layout 'mailer'
helper :application
include Redmine::I18n

	def sendRejectionEmail(loginuser,user,wktime,unitLabel,unit)
		set_language_if_valid(user.language)
		if !unitLabel.blank?
			subject="#{l(:label_wk_reject_expense)} #{wktime.begin_date}"
			body= l(:label_wk_expense_reject)
			total="#{l(:label_total)} #{l(:label_wkexpense)}  : #{unit} #{wktime.hours}"
		else
			subject=" #{l(:label_wk_reject_timesheet)} #{wktime.begin_date}"
			body= l(:label_wk_timesheet_reject)
			total="#{l(:label_total)} #{l(:field_hours)} : #{wktime.hours}"
		end

		body +="\n #{l(:field_name)} : #{user.firstname} #{user.lastname} \n #{total}"
		body +="\n #{l(:label_wk_submittedon)} : #{wktime.submitted_on} \n #{l(:label_wk_rejectedby)} : #{loginuser.firstname} #{loginuser.lastname}"
		body +="\n #{l(:label_wk_rejectedon)} : #{wktime.statusupdate_on} \n #{l(:label_wk_reject_reason)} : #{wktime.notes}"
		body +="\n"
		mail :from => Setting.mail_from, :to => user.mails, :subject => subject,:body => body
	end

	def nonSubmissionNotification(user,startDate)
		set_language_if_valid(user.language)

		subject = "#{l(:label_wk_nonsub_mail_subject)}" + " " + startDate.to_s
		body = !Setting.plugin_redmine_wktime['wktime_nonsub_mail_message'].blank? ?
		Setting.plugin_redmine_wktime['wktime_nonsub_mail_message'] : "#{l(:nonsub_mail_message_content)}"
		body += "\n #{l(:label_wk_submission_deadline)}" + " : " + "#{day_name(Setting.plugin_redmine_wktime['wktime_submission_deadline'].to_i)}"
		body += "\n #{l(:field_name)} : #{user.firstname} #{user.lastname} "
		body += "\n #{ l(:label_week) }" + " : " + startDate.to_s + " - " + (startDate+6).to_s

		mail :from => Setting.mail_from, :to => user.mails, :subject => subject, :body => body
	end

	def submissionReminder(user, mngrArr, weeks, emailNotes, label_te)
		set_language_if_valid(user.language)

		subject = l(:wk_submission_reminder, label_te)
		body = l(:wk_sub_reminder_text, label_te) + "\n" + weeks.join("\n")
		body += "\n" + emailNotes if !emailNotes.blank?
		body += "\n"

		mail :from => Setting.mail_from, :to => user.mails, :reply_to => User.current.mail,
		:cc => (mngrArr.blank? ? nil : (mngrArr[0].blank? ? nil : mngrArr[0].mail)), :subject => subject, :body => body
	end

	def approvalReminder(mgr, userList, emailNotes, label_te)
		set_language_if_valid(mgr.language)

		subject = l(:wk_approval_reminder, label_te)
		body = "#{l(:wk_appr_reminder_text, label_te)}" + "\n"
		body += userList
		body += "\n" + emailNotes if !emailNotes.blank?
		body += "\n"

		mail :from => Setting.mail_from, :to => mgr.mails, :reply_to => User.current.mail, :subject => subject, :body => body
	end

	def sendConfirmationMail(userList, isSub, label_te)
		set_language_if_valid(User.current.language)

		subject = isSub ? l(:wk_submission_reminder, label_te) : l(:wk_approval_reminder, label_te)
		body = (isSub ? "#{l(:wk_sub_confirmation_text, label_te)}" : "#{l(:wk_appr_confirmation_text, label_te)}" ) + "\n" + userList

		mail :from => Setting.mail_from, :to => User.current.mails, :subject => subject, :body => body
	end

	def email_user(subject, language, email_id, emailNotes, ccMailId)

		unless language.blank?
			set_language_if_valid(language)
		end
		mail :from => Setting.mail_from, :to => email_id, :reply_to => User.current.mail, :subject => subject, :body => emailNotes, :cc => ccMailId
	end
	
	def send_mail(data)
		language = data[:language]
		set_language_if_valid(language) if language.present?
		begin
			mail :from => Setting.mail_from, :to => data[:to], :reply_to => data[:reply_to], :subject => data[:subject], :body => data[:body], :cc => data[:cc]
		rescue => e
			Rails.logger.error "Mail send error: #{e.message}"
		end
	end

	def announcement_published(user, announcement)
		set_language_if_valid(user.language)
		body = "#{announcement.title}\n\n#{announcement.body}\n"
		mail :from => Setting.mail_from, :to => user.mail, :subject => announcement.title.to_s, :body => body
	end

	def leave_approval_escalated(user, leave_req, step_position)
		set_language_if_valid(user.language)
		subject = "#{l(:label_leave_request)} - #{l(:label_wk_escalated)}"
		body = "#{leave_req.user.name}: #{leave_req.start_date} - #{leave_req.end_date}\n"
		body += "#{l(:label_wk_flow_step)} #{step_position}\n"
		mail :from => Setting.mail_from, :to => user.mail, :subject => subject, :body => body
	end

	def workforce_conflict(user, conflict)
		set_language_if_valid(user.language)
		subject = "#{l(:label_wk_wf_conflicts)} - #{conflict.kind}"
		body = "#{user.name}: #{conflict.from_date} - #{conflict.to_date}\n"
		body += "#{conflict.note}\n"
		mail :from => Setting.mail_from, :to => user.mail, :subject => subject, :body => body
	end

	def send_verification_code(email, code)
		subject = l(:label_payment_verification_code)
		body = l(:text_verification_code_body, code: code)
		body += "\n\n" + l(:text_verification_code_expiry)
		
		mail :from => Setting.mail_from, :to => email, :subject => subject, :body => body
	end
 end
