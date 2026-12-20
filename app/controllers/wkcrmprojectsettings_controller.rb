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

# Per-project CRM switches: which CRM features are on for a project.
class WkcrmprojectsettingsController < WkcrmController
  include WktimeHelper

  before_action :require_login
  skip_before_action :check_admin_perm

  def index
    unless validateERPPermission('A_CRM_PRVLG')
      render_403
      return
    end
    @projects = Project.active.order(:name).to_a
    @settings = @projects.each_with_object({}) do |project, acc|
      acc[project.id] = WkCrmProjectSetting.for_project(project.id)
    end
    @features = WkCrmProjectSetting::FEATURES.keys
  end

  def update
    unless validateERPPermission('A_CRM_PRVLG')
      render_403
      return
    end
    submitted = params[:settings] || {}
    submitted.each_key do |project_id|
      project = Project.find_by(:id => project_id.to_i)
      next if project.nil?
      selected = submitted[project_id] || {}
      WkCrmProjectSetting::FEATURES.each_key do |feature|
        WkCrmProjectSetting.set(project.id, feature, selected[feature].to_s == '1')
      end
    end
    flash[:notice] = l(:notice_successful_update)
    redirect_to :controller => 'wkcrmprojectsettings', :action => 'index'
  end
end
