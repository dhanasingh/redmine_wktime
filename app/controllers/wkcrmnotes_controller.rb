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

class WkcrmnotesController < WkcrmController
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
    noteable = find_noteable(params[:noteable_type], params[:noteable_id])
    if noteable.nil?
      render_403
      return
    end
    note = WkCrmNote.new(:noteable_type => params[:noteable_type], :noteable_id => noteable.id,
                         :user_id => User.current.id, :note => params[:note].to_s.strip,
                         :is_private => params[:is_private].to_s == '1')
    if note.save
      flash[:notice] = l(:notice_successful_create)
    else
      flash[:error] = note.errors.full_messages.join(', ')
    end
    redirect_to_back(noteable)
  end

  def destroy
    note = WkCrmNote.find_by(:id => params[:id])
    if note.nil?
      render_403
      return
    end
    unless note.user_id == User.current.id || validateERPPermission('A_CRM_PRVLG')
      render_403
      return
    end
    noteable = note.noteable
    note.destroy
    flash[:notice] = l(:notice_successful_delete)
    redirect_to_back(noteable)
  end

  private

  def find_noteable(type, id)
    return nil unless WkCrmNote::NOTEABLE_TYPES.include?(type.to_s)
    type.to_s.constantize.find_by(:id => id)
  end

  # Back to the record's edit page, whatever controller sent the request.
  def redirect_to_back(noteable)
    if params[:back].present?
      redirect_to params[:back]
    else
      redirect_to edit_params_for(noteable)
    end
  end

  # Every CRM edit action reads its own parameter name.
  def edit_params_for(noteable)
    case noteable.class.name
    when 'WkCrmContact'
      { :controller => 'wkcrmcontact', :action => 'edit', :contact_id => noteable.id }
    when 'WkAccount'
      { :controller => 'wkcrmaccount', :action => 'edit', :account_id => noteable.id }
    when 'WkLead'
      { :controller => 'wklead', :action => 'edit', :lead_id => noteable.id }
    else
      { :controller => 'wkopportunity', :action => 'edit', :opp_id => noteable.id }
    end
  end
end
