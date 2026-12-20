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

# Lists CRM contacts and accounts that look like duplicates and merges a
# duplicate into the record that is kept.
class WkcrmduplicatesController < WkcrmController
  include WktimeHelper

  before_action :require_login
  # the inherited destroy check is for the CRM records themselves; these
  # controllers do their own permission check per action
  skip_before_action :check_admin_perm

  def index
    unless check_permission
      render_403
      return
    end
    @contact_groups = WkCrmContact.duplicate_groups
    @account_groups = WkAccount.duplicate_groups
  end

  def merge
    unless validateERPPermission('A_CRM_PRVLG')
      render_403
      return
    end
    model = params[:kind].to_s == 'account' ? WkAccount : WkCrmContact
    survivor = model.find_by(:id => params[:survivor_id])
    duplicate = model.find_by(:id => params[:duplicate_id])
    if survivor.nil? || duplicate.nil? || survivor.id == duplicate.id
      flash[:error] = l(:error_wk_crm_merge_invalid)
      redirect_to :action => 'index'
      return
    end
    model.merge_into(survivor, duplicate)
    flash[:notice] = l(:notice_wk_crm_merged, :name => survivor.name)
    redirect_to :action => 'index'
  rescue ActiveRecord::RecordNotDestroyed, ActiveRecord::StatementInvalid => e
    flash[:error] = l(:error_wk_crm_merge_failed, :message => e.message)
    redirect_to :action => 'index'
  end
end
