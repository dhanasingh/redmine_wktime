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

class WkRfq < ApplicationRecord

  has_many :rfq_quotes, foreign_key: "rfq_id", class_name: "WkRfqQuote"
  has_many :quotes, through: :rfq_quotes, :dependent => :restrict_with_error
  has_many :purchase_orders, through: :quotes
  after_create_commit :send_notification
  has_many :notifications, as: :source, class_name: "WkUserNotification", :dependent => :destroy

  def webhook_payload_api_template
    File.expand_path('../views/wkrfq/show.api.rsb', __dir__)
  end

  # ERPmine uses created_at/updated_at, not created_on/updated_on.
  def webhook_payload_timestamp(action)
    timestamp = action == 'created' ? created_at : updated_at
    (timestamp || Time.current).iso8601
  end

  def send_notification
    if WkNotification.notify('rfqCreated')
      emailNotes = l(:label_rfq)+": " + (self.name) +" "+l(:label_has_created)+ "\n\n" + l(:label_redmine_administrator)
      userId = (WkPermission.permissionUser('B_PUR_PRVLG') + WkPermission.permissionUser('A_PUR_PRVLG')).uniq
      subject = l(:label_rfq) + " " + l(:label_notification)
      WkNotification.notification(userId, emailNotes, subject, self, 'rfqCreated')
    end
  end
end
