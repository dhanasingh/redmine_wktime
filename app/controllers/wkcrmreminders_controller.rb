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

# Activity reminders: due (reminder_on on or before today) and upcoming.
class WkcrmremindersController < WkcrmController
  include WktimeHelper

  before_action :require_login
  skip_before_action :check_admin_perm

  def index
    unless check_permission
      render_403
      return
    end
    @today = Date.current
    @due = WkCrmActivity.reminders_due(@today).order(:reminder_on, :id).to_a
    @upcoming = WkCrmActivity.reminders_upcoming(@today + 1, @today + 30).order(:reminder_on, :id).to_a
  end

  def done
    unless check_permission
      render_403
      return
    end
    activity = WkCrmActivity.find_by(:id => params[:id])
    if activity.nil?
      render_403
      return
    end
    activity.update_columns(:reminder_done => true)
    flash[:notice] = l(:notice_successful_update)
    redirect_to action: 'index'
  end
end
