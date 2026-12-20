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

# CRM tags: attach a tag to a lead / account / contact / opportunity, detach
# it, and list every tag with the number of records carrying it.
class WkcrmtagsController < WkcrmController
  include WktimeHelper

  before_action :require_login
  skip_before_action :check_admin_perm

  def index
    unless check_permission
      render_403
      return
    end
    counts = WkCrmTagging.group(:tag_id).count
    @tags = WkCrmTag.order(:name).map { |tag| { :tag => tag, :count => counts[tag.id].to_i } }
  end

  def create
    unless check_permission
      render_403
      return
    end
    taggable = find_taggable(params[:taggable_type], params[:taggable_id])
    if taggable.nil?
      render_403
      return
    end
    tagging = taggable.add_tag(params[:tag], User.current)
    if tagging.nil?
      flash[:error] = l(:error_wk_crm_tag_blank)
    else
      flash[:notice] = l(:notice_successful_create)
    end
    redirect_to crm_record_edit_path(taggable)
  end

  def destroy
    unless check_permission
      render_403
      return
    end
    if params[:tag_id].present?
      unless validateERPPermission('A_CRM_PRVLG')
        render_403
        return
      end
      tag = WkCrmTag.find_by(:id => params[:tag_id])
      if tag.nil?
        render_403
        return
      end
      tag.destroy
      flash[:notice] = l(:notice_successful_delete)
      redirect_to :controller => 'wkcrmtags', :action => 'index'
      return
    end
    tagging = WkCrmTagging.find_by(:id => params[:id])
    if tagging.nil?
      render_403
      return
    end
    taggable = tagging.taggable
    tagging.destroy
    flash[:notice] = l(:notice_successful_delete)
    if taggable.nil?
      redirect_to :controller => 'wkcrmtags', :action => 'index'
    else
      redirect_to crm_record_edit_path(taggable)
    end
  end

  private

  def find_taggable(type, id)
    return nil unless WkCrmTagging::TAGGABLE_TYPES.include?(type.to_s)
    type.to_s.constantize.find_by(:id => id)
  end
end
