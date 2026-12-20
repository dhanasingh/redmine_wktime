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

# Saving, applying and deleting CRM list filters. A filter is the hash the list
# controller keeps in session[controller_name], so applying a query writes that
# session key and redirects to the list.
class WkcrmqueriesController < WkcrmController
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
    target = params[:target].to_s
    unless WkCrmQuery::TARGETS.include?(target)
      render_403
      return
    end
    name = params[:name].to_s.strip
    if name.empty?
      flash[:error] = l(:error_wk_crm_query_name_required)
      redirect_to "/#{target}"
      return
    end
    filter_hash = session[target].respond_to?(:to_unsafe_h) ? session[target].to_unsafe_h : (session[target] || {})
    query = WkCrmQuery.save_filters(User.current.id, target, name, filter_hash, params[:is_shared].to_s == '1')
    if query.persisted?
      flash[:notice] = l(:notice_successful_create)
    else
      flash[:error] = query.errors.full_messages.join(', ')
    end
    redirect_to "/#{target}"
  end

  def apply
    unless check_permission
      render_403
      return
    end
    query = WkCrmQuery.find_by(:id => params[:id])
    if query.nil? || !(query.user_id == User.current.id || query.is_shared)
      render_403
      return
    end
    session[query.target] = query.filters_hash
    redirect_to "/#{query.target}"
  end

  def destroy
    unless check_permission
      render_403
      return
    end
    query = WkCrmQuery.find_by(:id => params[:id])
    if query.nil? || (query.user_id != User.current.id && !validateERPPermission('A_CRM_PRVLG'))
      render_403
      return
    end
    target = query.target
    query.destroy
    flash[:notice] = l(:notice_successful_delete)
    redirect_to "/#{target}"
  end
end
