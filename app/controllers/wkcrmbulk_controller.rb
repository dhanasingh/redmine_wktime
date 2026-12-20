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

# Bulk edit and bulk delete for the CRM lists (lead, opportunity, contact).
# Bulk mail uses the existing POST /wkcrm/bulk_email endpoint.
class WkcrmbulkController < WkcrmController
  include WktimeHelper

  KINDS = {
    'lead' => { :model => 'WkLead', :target => 'wklead', :statuses => %w[N A IP C RC L] },
    'opportunity' => { :model => 'WkOpportunity', :target => 'wkopportunity', :statuses => [] },
    'contact' => { :model => 'WkCrmContact', :target => 'wkcrmcontact', :statuses => [] }
  }.freeze

  before_action :require_login
  skip_before_action :check_admin_perm

  def update
    unless check_permission
      render_403
      return
    end
    kind = params[:kind].to_s
    config = KINDS[kind]
    if config.nil?
      render_403
      return
    end
    if params[:bulk_action].to_s == 'delete'
      unless validateERPPermission('A_CRM_PRVLG')
        render_403
        return
      end
      count = config[:model].constantize.where(:id => selected_ids).delete_all
      flash[:notice] = l(:notice_wk_crm_bulk_deleted, :count => count)
      redirect_to "/#{config[:target]}"
      return
    end
    if params[:bulk_action].to_s == 'mail'
      subject = params[:mail_subject].to_s
      body = params[:mail_body].to_s
      emails = selected_emails(kind)
      if emails.empty? || subject.empty? || body.empty?
        flash[:error] = l(:error_wk_crm_bulk_mail)
        redirect_to "/#{config[:target]}"
        return
      end
      sent = deliver_crm_bulk_email(emails, subject, body)
      flash[:notice] = l(:notice_wk_crm_bulk_mailed, :count => sent)
      redirect_to "/#{config[:target]}"
      return
    end
    assigned = params[:assigned_user_id].presence
    status = params[:status].presence
    if assigned.blank? && status.blank?
      flash[:error] = l(:error_wk_crm_bulk_nothing)
      redirect_to "/#{config[:target]}"
      return
    end
    updated = 0
    config[:model].constantize.where(:id => selected_ids).find_each do |record|
      record.assigned_user_id = assigned.to_i if assigned.present? && record.respond_to?(:assigned_user_id=)
      record.status = status if status.present? && config[:statuses].include?(status)
      updated += 1 if record.save(:validate => false)
    end
    flash[:notice] = l(:notice_wk_crm_bulk_updated, :count => updated)
    redirect_to "/#{config[:target]}"
  end

  private

  def selected_ids
    Array(params[:ids]).map(&:to_i).reject(&:zero?).uniq
  end

  def selected_emails(kind)
    ids = selected_ids
    emails = case kind
             when 'contact'
               WkCrmContact.where(:id => ids).includes(:address).map { |contact| contact.address&.email }
             when 'lead'
               WkLead.where(:id => ids).includes(:contact => :address).map { |lead| lead.contact&.address&.email }
             when 'opportunity'
               WkOpportunity.where(:id => ids).includes(:parent).map do |opportunity|
                 parent = opportunity.parent
                 parent.respond_to?(:address) ? parent.address&.email : nil
               end
             else
               []
             end
    emails.map { |email| email.to_s.strip }.reject(&:empty?).uniq
  end
end
