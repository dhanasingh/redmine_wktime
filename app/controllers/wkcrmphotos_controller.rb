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

# Contact photo: upload, remove, and serve the stored image (the thumbnail in
# the contact list and the larger photo on the contact page both load it).
class WkcrmphotosController < WkcrmController
  include WktimeHelper

  before_action :require_login
  skip_before_action :check_admin_perm

  def show
    unless check_permission
      render_403
      return
    end
    contact = WkCrmContact.find_by(:id => params[:id])
    if contact.nil? || !contact.photo?
      render_404
      return
    end
    send_data(contact.photo_data, :type => contact.photo_content_type,
              :disposition => 'inline', :filename => contact.photo_file_name.to_s)
  end

  def create
    unless check_permission
      render_403
      return
    end
    contact = WkCrmContact.find_by(:id => params[:contact_id])
    if contact.nil?
      render_403
      return
    end
    upload = params[:photo]
    if upload.blank? || !upload.respond_to?(:read)
      flash[:error] = l(:error_wk_crm_photo_no_file)
      redirect_to crm_record_edit_path(contact)
      return
    end
    unless WkCrmContact.photo_allowed?(upload.content_type, upload.size)
      flash[:error] = l(:error_wk_crm_photo_type)
      redirect_to crm_record_edit_path(contact)
      return
    end
    contact.attach_photo(upload)
    flash[:notice] = l(:notice_successful_update)
    redirect_to crm_record_edit_path(contact)
  end

  def destroy
    unless check_permission
      render_403
      return
    end
    contact = WkCrmContact.find_by(:id => params[:id])
    if contact.nil?
      render_403
      return
    end
    contact.remove_photo
    flash[:notice] = l(:notice_successful_delete)
    redirect_to crm_record_edit_path(contact)
  end
end
