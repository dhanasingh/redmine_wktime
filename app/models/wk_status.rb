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

class WkStatus < ApplicationRecord
  belongs_to :status_for, :polymorphic => true

  validates_presence_of :status_date, :status

  after_save :sync_leave_req_status

  private

  def sync_leave_req_status
    return unless status_for_type == 'WkLeaveReq' && status_for_id.present?
    return unless WkLeaveReq.column_names.include?('status')

    latest = WkStatus
             .where(status_for_type: 'WkLeaveReq', status_for_id: status_for_id)
             .order(status_date: :desc, id: :desc)
             .first
    WkLeaveReq.where(id: status_for_id).update_all(status: latest.status) if latest
  end
end