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

class WkuserController < WkbaseController
  
  menu_item :wkattendance
  include WkpayrollHelper
	include WktimeHelper

	before_action :require_login
  before_action :check_perm_and_redirect, :only => [:edit, :save]
  before_action :check_save_perm, :only => [:save]
  before_action :check_hr_admin_perm, :only => [:directory, :org_chart, :organization, :org_enum_save, :org_enum_destroy]

  accept_api_auth :index, :edit

  def index
		if validateERPPermission('A_EMP')
      sort_init "updated_at", "desc"
      sort_update "user_name" => "CONCAT(users.firstname, users.lastname)",
                "email" => "email_addresses.address"
      set_filter_session
      getUsersAndGroups
      @status = getSession(:status) == "0" ? nil : getSession(:status) || 1

      entries = User.joins(:email_address).reorder(sort_clause)
      loc_ids = WkLocation.accessible_location_ids
      if loc_ids
        entries = entries.joins("INNER JOIN wk_users ON wk_users.user_id = users.id")
                         .where(wk_users: { location_id: loc_ids.presence || [-1] })
      end
      if @status.present?
        entries = entries.where("users.status = ? ", @status)
      end
      if getSession(:group_id).present?
        entries = entries.in_group(getSession(:group_id))
      end
      if getSession(:name).present?
        name_like = "%#{getSession(:name)}%"
        entries = entries.where(
          "LOWER(users.firstname) LIKE LOWER(?) OR LOWER(users.lastname) LIKE LOWER(?) OR LOWER(users.login) LIKE LOWER(?)",
          name_like, name_like, name_like
        )
      end

      respond_to do |format|
        format.html do
          @user_count = entries.length
          @user_pages = Paginator.new @user_count, per_page_option, params["page"]
          @userEntries = entries.limit(@user_pages.per_page).offset(@user_pages.offset).to_a
          render :layout => !request.xhr?
        end
        format.api do
          @entry_count = entries.count
          @offset, @limit = api_offset_and_limit
          @userEntries = entries.limit(@limit).offset(@offset).to_a
        end
        format.csv do
          headers = {user: l(:field_user), email: l(:field_mail), role: l(:field_role), joindate: l(:field_join_date) }
          data = entries.map{|e| {user: e.name, email: e.mail, role: e&.erpmineuser&.role, joindate: e&.erpmineuser&.join_date }}
          send_data(csv_export(headers: headers, data: data), type: "text/csv; header=present", filename: "employee.csv")
        end
      end
    else
      # There is no profile.api.rsb, so the html fallback would be a missing
      # template for an API caller. 403 instead — /wkbase/my_account.json is the
      # tool for one's own record.
      api_request? ? render_403 : profile
    end
  end

  def edit
    # html swaps in the self-service profile for one's own record; the API always
    # gets the employee representation. Still gated on A_EMP by the before_action.
    if params[:id].to_i == User.current.id.to_i && !api_request?
      profile
    else
      @user = User.where("id =?", params[:id]).first
      @wkuser = @user&.erpmineuser
    end
  end

  def profile
    target_id = params[:user_id].to_i
    target_id = User.current.id unless target_id > 0
    if target_id != User.current.id && !validateERPPermission('A_EMP')
      render_403
      return
    end
    @user = User.find_by(id: target_id) || User.current
    @wkuser = @user.erpmineuser
    render :profile
  end

  def save
      errors = []
      wk_user = @user.erpmineuser
    # User.transaction do
      params[:erpmineuser][:address_id] = updateAddress
      
      # Update User model (parent_id)
      if @user.update(user_params)
        # Update WkUser model  
        wk_user.assign_attributes(wkUser_params(params[:erpmineuser]))
        if wk_user.save
          errors += handle_attachment_ids if params[:attachment_ids].present?
          errors += handle_attachments if params[:attachments].present?
        else
          errors = wk_user.errors.full_messages
        end
      else
        errors = @user.errors.full_messages
      end
    # rescue => e
    #   errors << e.message
    # end
    
    if errors.present?
      flash[:error] = errors.join("<br>")
      redirect_to action: "edit", tab: "wkuser", id: @user.id
    else
      flash[:notice] = l(:notice_successful_update)
      redirect_to action: "index", tab: "wkuser"
    end
  end

  private

  def wkUser_params(wkParams)
    wkParams.permit(:user_id, :role_id, :id1, :id2, :id3, :join_date, :birth_date, :termination_date, :gender, :bank_name,
      :bank_code, :loan_acc_number, :custom_number1, :custom_number2, :custom_date1, :custom_date2, :is_schedulable,
      :billing_rate, :billing_currency, :location_id, :perm_location, :department_id, :address_id, :shift_id, :created_by_user_id, :updated_by_user_id,
      :source_id, :source_type, :retirement_account, :marital_id, :state_insurance,:employee_id, :emerg_type_id, :emergency_contact,
      :dept_section_id, :notes, :auto_approve_device, :allow_multi_device, :position_id, :job_grade_id, :cost_center_id)
  end

	def set_filter_session
		@filters = [:group_id, :name, :status]
		super(@filters)
  end

  def get_filter(key)
    return session[controller_name] && session[controller_name][key]
  end

	def check_perm_and_redirect
		unless validateERPPermission('A_EMP') && User.exists?(params[:id] || "")
			render_403
			return
		end
	end

	def check_save_perm
    @user = User.find_by(id: params[:id] || "")
    unless validateERPPermission('A_EMP') && @user.present? && @user&.id != User.current.id
        render_403
        return
    end
	end

  def check_hr_admin_perm
    unless validateERPPermission('A_EMP')
      render_403
      return
    end
  end

  def user_params
    params.permit(:parent_id)
  end

  def handle_attachment_ids
    errors = []
    attachments = Attachment.where(id: params[:attachment_ids].split(","))
    
    attachments.each do |attachment|
      new_attrs = attachment.attributes.merge(
        id: nil, 
        container_id: @user.id, 
        container_type: "Principal"
      )
      new_attachment = Attachment.new(new_attrs)
      errors += new_attachment.errors.full_messages unless new_attachment.save
    end
    
    errors
  end

  def handle_attachments
    result = save_attachments(@user.id, params[:attachments], params[:container_type])
    result.is_a?(String) ? [result] : []
  end

  public

  def directory
    @q = params[:q].to_s.strip
    scope = User.active.order(:firstname, :lastname)
    if @q.present?
      like = Redmine::Database.postgresql? ? 'ILIKE' : 'LIKE'
      scope = scope.where("firstname #{like} ? OR lastname #{like} ? OR login #{like} ?", "%#{@q}%", "%#{@q}%", "%#{@q}%")
    end
    @employee_count = scope.count
    @employee_pages = Paginator.new @employee_count, per_page_option, params["page"]
    @employees = scope.limit(@employee_pages.per_page).offset(@employee_pages.offset).to_a
  end

  def org_chart
    @users = User.active.includes(:wk_user).order(:firstname, :lastname).to_a
    @by_manager = @users.group_by { |u| u.parent_id }
  end

  ORG_ENUM_TYPES = %w[DP PS JG CC].freeze

  def organization
    @org_tab = params[:org_tab].presence || 'departments'
    @departments  = WkCrmEnumeration.where(enum_type: 'DP').order(:position, :name).to_a
    @positions    = WkCrmEnumeration.where(enum_type: 'PS').order(:position, :name).to_a
    @job_grades   = WkCrmEnumeration.where(enum_type: 'JG').order(:position, :name).to_a
    @cost_centers = WkCrmEnumeration.where(enum_type: 'CC').order(:position, :name).to_a
    @locations    = WkLocation.order(:name).to_a
    @skills       = WkSkill.includes(:skill_set, :user).order(:id).limit(50).to_a
    @counts = {
      'DP' => WkUser.where.not(department_id: nil).group(:department_id).count,
      'PS' => WkUser.where.not(position_id: nil).group(:position_id).count,
      'JG' => WkUser.where.not(job_grade_id: nil).group(:job_grade_id).count,
      'CC' => WkUser.where.not(cost_center_id: nil).group(:cost_center_id).count
    }
  end

  def org_enum_save
    enum_type = params[:enum_type].to_s
    unless ORG_ENUM_TYPES.include?(enum_type)
      flash[:error] = l(:notice_not_authorized)
      redirect_to action: 'organization', org_tab: params[:org_tab]
      return
    end

    entry = params[:enum_id].present? ? WkCrmEnumeration.find_by(id: params[:enum_id]) : WkCrmEnumeration.new
    if entry.nil?
      flash[:error] = l(:notice_not_authorized)
      redirect_to action: 'organization', org_tab: params[:org_tab]
      return
    end

    entry.name = params[:enum_name]
    entry.position = params[:enum_position]
    entry.active = params[:enum_active].to_s == '1'
    entry.enum_type = enum_type

    if entry.save
      flash[:notice] = l(:notice_successful_update)
    else
      flash[:error] = entry.errors.full_messages.join("<br>")
    end
    redirect_to action: 'organization', org_tab: params[:org_tab]
  end

  def org_enum_destroy
    entry = WkCrmEnumeration.find_by(id: params[:enum_id], enum_type: ORG_ENUM_TYPES)
    if entry.nil?
      flash[:error] = l(:notice_not_authorized)
    else
      used = WkUser.where(department_id: entry.id).or(WkUser.where(position_id: entry.id))
                   .or(WkUser.where(job_grade_id: entry.id)).or(WkUser.where(cost_center_id: entry.id)).exists?
      if used
        flash[:error] = l(:error_wk_org_unit_in_use)
      else
        entry.destroy
        flash[:notice] = l(:notice_successful_delete)
      end
    end
    redirect_to action: 'organization', org_tab: params[:org_tab]
  end

end
