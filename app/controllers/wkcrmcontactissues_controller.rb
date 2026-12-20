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

# Links Redmine issues to a CRM contact.
class WkcrmcontactissuesController < WkcrmController
  include WktimeHelper

  before_action :require_login
  # the inherited destroy check is for the CRM records themselves; these
  # controllers do their own permission check per action
  skip_before_action :check_admin_perm

  def create
    unless check_permission
      render_403
      return
    end
    contact = WkCrmContact.find_by(:id => params[:contact_id])
    issue = Issue.visible(User.current).find_by(:id => params[:issue_id].to_s.strip)
    if contact.nil? || issue.nil?
      flash[:error] = l(:error_wk_crm_contact_issue_not_found)
      redirect_to :controller => 'wkcrmcontact', :action => 'edit', :contact_id => params[:contact_id]
      return
    end
    link = WkCrmContactIssue.new(:contact_id => contact.id, :issue_id => issue.id)
    if link.save
      flash[:notice] = l(:notice_successful_update)
    else
      flash[:error] = link.errors.full_messages.join(', ')
    end
    redirect_to :controller => 'wkcrmcontact', :action => 'edit', :contact_id => contact.id
  end

  def destroy
    unless check_permission
      render_403
      return
    end
    link = WkCrmContactIssue.find_by(:id => params[:id])
    if link.nil?
      render_403
      return
    end
    contact_id = link.contact_id
    link.destroy
    flash[:notice] = l(:notice_successful_delete)
    redirect_to :controller => 'wkcrmcontact', :action => 'edit', :contact_id => contact_id
  end
end
