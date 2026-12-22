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

require 'csv'
class WkuserController < WkbaseController
  
  menu_item :wkattendance
  include WkpayrollHelper
	include WktimeHelper

	before_action :require_login
  before_action :check_perm_and_redirect, :only => [:edit, :save, :show, :employment, :employment_save, :termination_new, :terminate, :export, :rehire, :rehire_save]
  before_action :check_save_perm, :only => [:employment_save, :terminate, :rehire_save]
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
          @userEntries = entries.preload(:wk_user => [:position, :department, :location]).limit(@user_pages.per_page).offset(@user_pages.offset).to_a
          render :layout => !request.xhr?
        end
        format.api do
          @entry_count = entries.count
          @offset, @limit = api_offset_and_limit
          @userEntries = entries.limit(@limit).offset(@offset).to_a
        end
        format.csv do
          headers = { user: l(:field_user), employee_id: l(:label_employee_id), position: l(:label_position),
                      department: l(:label_wk_department), manager: l(:label_wk_manager),
                      location: l(:label_wk_location), status: l(:field_status) }
          data = entries.preload(:wk_user => [:position, :department, :location]).map do |e|
            wk_user = e.wk_user
            { user: e.name, employee_id: wk_user&.employee_id, position: wk_user&.position&.name,
              department: wk_user&.department&.name, manager: e.supervisor&.name,
              location: wk_user&.location&.name, status: e.status }
          end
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
    @user = User.where("id =?", params[:id]).first
    @wkuser = @user&.erpmineuser
    load_employee_edit_options
  end

  # My profile is the scraped employee page (the same page as wkuser#show) for
  # the signed in user; ?user_id= opens a colleague when the viewer may see one.
  # Removes an employee record created by mistake: the wk_users row, and the
  # Redmine login too when it has never been used. Refuses for the signed-in
  # user and for Redmine administrators.
  def destroy
    unless validateERPPermission('A_EMP')
      render_403
      return
    end
    user = User.find_by(:id => params[:id])
    if user.nil? || user.admin? || user.id == User.current.id
      flash[:error] = l(:notice_not_authorized)
      redirect_to action: 'directory'
      return
    end
    WkUser.where(:user_id => user.id).delete_all
    user.destroy if user.last_login_on.nil?
    WkHrAuditLog.record!('employee.deleted', nil, { :employee => user.name })
    flash[:notice] = l(:notice_successful_delete)
    redirect_to action: 'directory'
  end

  def profile
    target_id = params[:user_id].to_i
    target_id = User.current.id unless target_id > 0
    if target_id != User.current.id && !validateERPPermission('A_EMP')
      render_403
      return
    end
    @user = profile_user(target_id) || User.current
    @wkuser = @user.erpmineuser
    load_employee_profile
    render :action => 'show'
  end

  def show
    @user = profile_user(params[:id])
    if @user.nil?
      render_403
      return
    end
    @wkuser = @user.erpmineuser
    load_employee_profile
  end

  # The employee profile page (wkuser#show, also rendered by wkuser#profile).
  # Everything the page shows is preloaded: the page used to run ~65 queries.
  def profile_user(id)
    User.includes(:supervisor,
                  :wk_user => [:position, :department, :location, :job_grade, :cost_center, :role,
                               :marital, :emerg_type, :dept_section, :shift, :permitted_location, :address])
        .find_by(:id => id)
  end

  # Assigns an asset to the employee from the employee page.
  def asset_assign
    user = User.find_by(:id => params[:id])
    if user.nil?
      render_403
      return
    end
    unless validateERPPermission('A_EMP') || validateERPPermission('A_ATTEND') || user.id == User.current.id
      render_403
      return
    end
    attrs = param_hash(params[:asset])
    if attrs[:name].to_s.strip.empty?
      flash[:error] = l(:error_wk_asset_name_required)
      redirect_to action: 'show', id: user.id
      return
    end
    asset = WkEmployeeAsset.new(:user_id => user.id, :name => attrs[:name].to_s.strip,
                                :tag => attrs[:tag].to_s.strip.presence,
                                :serial_number => attrs[:serial_number].to_s.strip.presence,
                                :issued_on => attrs[:assigned_on].presence,
                                :created_by_user_id => User.current.id)
    if asset.save
      WkHrAuditLog.record!('employee.asset_assigned', user, { :asset => asset.name, :tag => asset.tag })
      flash[:notice] = l(:notice_successful_update)
    else
      flash[:error] = asset.errors.full_messages.join('<br>')
    end
    redirect_to action: 'show', id: user.id
  end

  def load_employee_profile
    @assets = WkEmployeeAsset.where(:user_id => @user.id).order(:id).to_a if @user.present?
    @direct_reports = User.where(parent_id: @user.id).includes(:wk_user => :position)
                          .order(:firstname, :lastname).to_a
    name = @user.name.to_s
    parts = name.split(' ').reject(&:blank?)
    @initials = parts.first(2).map { |part| part[0].to_s.upcase }.join
    @employment_active = @wkuser&.termination_date.blank? || @wkuser.termination_date >= Date.current
  end

  def employment
    @user = User.find_by(id: params[:id])
    if @user.nil?
      render_403
      return
    end
    @wkuser = @user.erpmineuser
    load_employment_options
  end

  def termination_new
    @user = User.find_by(:id => params[:id])
    if @user.nil?
      render_403
      return
    end
    @wkuser = @user.erpmineuser
    render :action => 'termination'
  end

  # One employment change: the new values are applied and every field that
  # actually changed is written to the employment history.
  def employment_save
    wk_user = @user.erpmineuser
    attrs = params[:change] || params[:employment] || {}
    before = {
      'department' => wk_user.department_id, 'position' => wk_user.position_id,
      'job_grade' => wk_user.job_grade_id, 'cost_center' => wk_user.cost_center_id,
      'location' => wk_user.location_id, 'employment_type' => wk_user.employment_type,
      'employment_status' => wk_user.employment_status.presence || 'active',
      'fte' => wk_user.fte, 'manager' => @user.parent_id
    }
    wk_user.department_id = attrs[:department_id] if attrs.key?(:department_id)
    wk_user.position_id = attrs[:position_id] if attrs.key?(:position_id)
    wk_user.job_grade_id = attrs[:job_grade_id] if attrs.key?(:job_grade_id)
    wk_user.cost_center_id = attrs[:cost_center_id] if attrs.key?(:cost_center_id)
    wk_user.location_id = attrs[:location_id] if attrs.key?(:location_id)
    wk_user.employment_type = attrs[:employment_type] if attrs[:employment_type].present?
    wk_user.employment_status = attrs[:employment_status] if attrs[:employment_status].present?
    wk_user.fte = attrs[:fte] if attrs.key?(:fte)
    wk_user.join_date = attrs[:join_date].presence if attrs[:join_date].present?
    wk_user.probation_end_date = attrs[:probation_end_date].presence if attrs[:probation_end_date].present?
    wk_user.contract_end_date = attrs[:contract_end_date].presence if attrs[:contract_end_date].present?
    wk_user.updated_by_user_id = User.current.id
    @user.parent_id = attrs[:manager_id].presence if attrs.key?(:manager_id)
    after = {
      'department' => wk_user.department_id, 'position' => wk_user.position_id,
      'job_grade' => wk_user.job_grade_id, 'cost_center' => wk_user.cost_center_id,
      'location' => wk_user.location_id, 'employment_type' => wk_user.employment_type,
      'employment_status' => wk_user.employment_status.presence || 'active',
      'fte' => wk_user.fte, 'manager' => @user.parent_id
    }
    if wk_user.save
      @user.save(:validate => false)
      WkEmploymentChange.record(@user.id, attrs[:effective_from].presence, attrs[:change_reason], attrs[:note],
                                before, after, User.current.id)
      WkHrAuditLog.record!('employee.employment_changed', @user, { :reason => attrs[:change_reason] })
      flash[:notice] = l(:notice_successful_update)
      redirect_to action: 'show', id: @user.id
    else
      flash[:error] = wk_user.errors.full_messages.join("<br>")
      redirect_to action: 'employment', id: @user.id
    end
  end

  def terminate
    wk_user = @user.erpmineuser
    attrs = params[:termination].is_a?(ActionController::Parameters) ? params[:termination] : ActionController::Parameters.new
    date = attrs[:termination_date].presence
    if date.blank?
      flash[:error] = l(:error_wk_termination_date_required)
      redirect_to action: 'show', id: @user.id
      return
    end
    wk_user.termination_date = date
    if attrs.key?(:termination_reason_code)
      wk_user.termination_reason_code = attrs[:termination_reason_code].presence
    end
    wk_user.termination_note = attrs[:note] if attrs.key?(:note)
    wk_user.updated_by_user_id = User.current.id
    if wk_user.save
      flash[:notice] = l(:notice_wk_employee_terminated)
    else
      flash[:error] = wk_user.errors.full_messages.join("<br>")
    end
    redirect_to action: 'show', id: @user.id
  end

  # Rehire a terminated employee: the termination record is cleared and a new
  # join date recorded.
  def rehire
    @user = User.find_by(:id => params[:id])
    if @user.nil?
      render_403
      return
    end
    @wkuser = @user.erpmineuser
    load_employment_options
  end

  def rehire_save
    wk_user = @user.erpmineuser
    attrs = params[:rehire] || {}
    join_date = attrs[:effective_from].presence || attrs[:join_date].presence
    wk_user.termination_date = nil
    wk_user.termination_reason_code = nil
    wk_user.termination_note = nil
    wk_user.employment_status = 'active'
    wk_user.join_date = join_date if join_date.present?
    wk_user.department_id = attrs[:department_id] if attrs.key?(:department_id)
    wk_user.position_id = attrs[:position_id] if attrs.key?(:position_id)
    wk_user.location_id = attrs[:location_id] if attrs.key?(:location_id)
    wk_user.employment_type = attrs[:employment_type] if attrs[:employment_type].present?
    wk_user.fte = attrs[:fte] if attrs.key?(:fte)
    wk_user.job_grade_id = attrs[:job_grade_id] if attrs.key?(:job_grade_id)
    wk_user.cost_center_id = attrs[:cost_center_id] if attrs.key?(:cost_center_id)
    @user.parent_id = attrs[:manager_id].presence if attrs.key?(:manager_id)
    wk_user.updated_by_user_id = User.current.id
    if wk_user.save
      WkHrAuditLog.record!('employee.rehired', @user, { :join_date => join_date })
      flash[:notice] = l(:notice_wk_employee_rehired)
    else
      flash[:error] = wk_user.errors.full_messages.join("<br>")
    end
    redirect_to action: 'show', id: @user.id
  end

  def export
    wk_user = @user&.erpmineuser
    data = {
      name: @user.name,
      login: @user.login,
      mail: @user.mail,
      employee_id: wk_user&.employee_id,
      position: wk_user&.position&.name,
      department: wk_user&.department&.name,
      location: wk_user&.location&.name,
      manager: @user.supervisor&.name,
      join_date: wk_user&.join_date,
      termination_date: wk_user&.termination_date,
      employment_type: wk_user&.employment_type,
      fte: wk_user&.fte,
      probation_end_date: wk_user&.probation_end_date,
      contract_end_date: wk_user&.contract_end_date,
      job_grade: wk_user&.job_grade&.name,
      cost_center: wk_user&.cost_center&.name,
      work_phone: wk_user&.address&.work_phone,
      personal_email: wk_user&.address&.email,
      personal_phone: wk_user&.address&.home_phone,
      home_address: wk_user&.address&.fullAddress,
      emergency_contact: wk_user&.emergency_contact
    }
    send_data(data.to_json, type: 'application/json', filename: "employee-#{@user.id}.json")
  end

  def save
    employee_update
  end

  # Saves the HR employee edit page (Identity / Key dates / Personal details).
  def employee_update
    attrs = params[:employee] || {}
    wk_user = @user.erpmineuser
    errors = []
    @user.firstname = attrs[:first_name].to_s.strip if attrs.key?(:first_name)
    @user.lastname = attrs[:last_name].to_s.strip if attrs.key?(:last_name)
    @user.mail = attrs[:work_email].to_s.strip if attrs[:work_email].present?
    if attrs[:login].present? && attrs[:login].to_s.strip != @user.login
      taken = User.where(:login => attrs[:login].to_s.strip).where.not(:id => @user.id).exists?
      if taken
        errors << l(:error_wk_login_taken, :login => attrs[:login].to_s.strip)
      else
        @user.login = attrs[:login].to_s.strip
      end
    end
    unless @user.save
      errors += @user.errors.full_messages
    end
    number = attrs[:employee_number].to_s.strip
    if number.present? && WkUser.where(:employee_id => number).where.not(:user_id => @user.id).exists?
      errors << l(:error_wk_employee_number_taken, :number => number)
    elsif attrs.key?(:employee_number)
      wk_user.employee_id = number.presence
    end
    wk_user.preferred_name = attrs[:preferred_name].to_s.strip.presence if attrs.key?(:preferred_name)
    wk_user.join_date = parse_employee_date(attrs[:hire_date]) if attrs.key?(:hire_date)
    wk_user.probation_end_date = parse_employee_date(attrs[:probation_end_date]) if attrs.key?(:probation_end_date)
    wk_user.contract_end_date = parse_employee_date(attrs[:contract_end_date]) if attrs.key?(:contract_end_date)
    wk_user.emergency_contact = attrs[:emergency_contact].to_s.strip.presence if attrs.key?(:emergency_contact)
    apply_employee_legacy_fields(wk_user, attrs)
    wk_user.updated_by_user_id = User.current.id
    if wk_user.save
      address = wk_user.address || WkAddress.new
      address.work_phone = attrs[:work_phone] if attrs.key?(:work_phone)
      address.email = attrs[:personal_email] if attrs.key?(:personal_email)
      address.home_phone = attrs[:personal_phone] if attrs.key?(:personal_phone)
      address.address1 = attrs[:home_address].to_s if attrs.key?(:home_address)
      apply_employee_address_fields(address, attrs)
      wk_user.update_column(:address_id, address.id) if address.save && wk_user.address_id != address.id
      errors += handle_attachments if params[:attachments].present?
      WkHrAuditLog.record!('employee.updated', @user, { :source => 'edit' })
    else
      errors += wk_user.errors.full_messages
    end
    if errors.present?
      flash[:error] = errors.join('<br>')
      redirect_to action: 'edit', id: @user.id
    else
      flash[:notice] = l(:notice_successful_update)
      redirect_to action: 'show', id: @user.id
    end
  end

  # New employee page. An employee is a Redmine user with a wk_users row; the
  # login may be an existing Redmine user (picked from the list) or a new
  # account created from the work e-mail.
  def employee_new
    unless validateERPPermission('A_EMP')
      render_403
      return
    end
    @employee = {}
    load_employee_form_options
  end

  def employee_create
    unless validateERPPermission('A_EMP')
      render_403
      return
    end
    attrs = params[:employee] || {}
    number = attrs[:employee_number].to_s.strip
    first_name = attrs[:first_name].to_s.strip
    last_name = attrs[:last_name].to_s.strip
    mail = attrs[:work_email].to_s.strip
    errors = []
    errors << "#{l(:field_employee_number)} #{l(:label_wk_is_required)}" if number.empty?
    errors << "#{l(:field_firstname)} #{l(:label_wk_is_required)}" if first_name.empty?
    errors << "#{l(:field_lastname)} #{l(:label_wk_is_required)}" if last_name.empty?
    errors << "#{l(:field_mail)} #{l(:label_wk_is_required)}" if mail.empty?
    if number.present? && WkUser.where(:employee_id => number).exists?
      errors << l(:error_wk_employee_number_taken, :number => number)
    end
    if errors.any?
      flash.now[:error] = errors.join('<br>')
      @employee = attrs.to_unsafe_h
      load_employee_form_options
      render :action => 'employee_new'
      return
    end
    user = attrs[:user_id].present? ? User.find_by(:id => attrs[:user_id]) : nil
    if user.present? && WkUser.where(:user_id => user.id).exists?
      flash.now[:error] = l(:error_wk_login_already_employee, :login => user.login)
      @employee = attrs.to_unsafe_h
      load_employee_form_options
      render :action => 'employee_new'
      return
    end
    if user.nil?
      user = User.new
      user.login = mail.split('@').first.to_s.gsub('+', '.').gsub(' ', '.')
      user.login = "employee#{WkUser.count + 1}" if user.login.blank?
      user.mail = mail
      user.status = User::STATUS_ACTIVE
      user.language = Setting.default_language
    end
    user.firstname = first_name
    user.lastname = last_name
    user.mail = mail if user.new_record?
    if user.save(:validate => false)
      wk = WkUser.find_or_initialize_by(:user_id => user.id)
      wk.employee_id = number
      wk.preferred_name = attrs[:preferred_name].to_s.strip.presence
      wk.join_date = parse_employee_date(attrs[:hire_date])
      wk.department_id = attrs[:department_id].presence
      wk.position_id = attrs[:position_id].presence
      wk.location_id = attrs[:location_id].presence
      wk.employment_type = attrs[:employment_type].presence
      wk.fte = attrs[:fte].presence || 1.0
      wk.job_grade_id = attrs[:job_grade_id].presence
      wk.cost_center_id = attrs[:cost_center_id].presence
      wk.legal_entity_id = attrs[:legal_entity_id].presence
      wk.probation_end_date = parse_employee_date(attrs[:probation_end_date])
      wk.contract_end_date = parse_employee_date(attrs[:contract_end_date])
      wk.emergency_contact = attrs[:emergency_contact].to_s.strip.presence
      wk.created_by_user_id = User.current.id
      if wk.save
        wk.save_address
        address = wk.address
        if address.present?
          address.work_phone = attrs[:work_phone].to_s.strip.presence
          address.home_phone = attrs[:personal_phone].to_s.strip.presence
          address.email = attrs[:personal_email].to_s.strip.presence
          address.address1 = attrs[:home_address].to_s.strip.presence
          address.save(:validate => false)
        end
        if attrs[:manager_id].present?
          user.update_column(:parent_id, attrs[:manager_id].to_i)
        end
        WkHrAuditLog.record!('employee.created', wk, { :employee_number => number })
        flash[:notice] = l(:notice_successful_create)
        redirect_to controller: 'wkuser', action: 'profile', user_id: user.id
        return
      end
      flash.now[:error] = wk.errors.full_messages.join('<br>')
    else
      flash.now[:error] = user.errors.full_messages.join('<br>')
    end
    @employee = attrs.to_unsafe_h
    load_employee_form_options
    render :action => 'employee_new'
  end

  def directory_scope
    @q = params[:q].to_s.strip
    @department_id = params[:department_id].presence
    @location_id = params[:location_id].presence
    @employment_type = params[:employment_type].presence
    @directory_status = params[:status].presence
    scope = User.active.order(:firstname, :lastname)
    if @q.present?
      like = Redmine::Database.postgresql? ? 'ILIKE' : 'LIKE'
      scope = scope.where("firstname #{like} ? OR lastname #{like} ? OR login #{like} ?", "%#{@q}%", "%#{@q}%", "%#{@q}%")
    end
    if @department_id.present?
      scope = scope.where(:id => WkUser.where(:department_id => @department_id).pluck(:user_id))
    end
    if @location_id.present?
      scope = scope.where(:id => WkUser.where(:location_id => @location_id).pluck(:user_id))
    end
    if @employment_type.present?
      scope = scope.where(:id => WkUser.where(:employment_type => @employment_type).pluck(:user_id))
    end
    if @directory_status.present?
      status_code = { 'current' => 1, 'locked' => 3 }.fetch(@directory_status.to_s, nil)
      scope = status_code.present? ? scope.where(:status => status_code) : scope
    end
    @departments = WkCrmEnumeration.where(:enum_type => 'DP').order(:name).to_a
    @locations = WkLocation.order(:name).to_a
    scope
  end

  # One row per employee: number, name, login, e-mail, department, location.
  def directory_csv(scope)
    lines = []
    lines << ['employee_number', 'first_name', 'last_name', 'login', 'work_email', 'department', 'location'].to_csv
    scope.each do |user|
      wk = WkUser.where(:user_id => user.id).first
      department = wk&.department_id.present? ? WkCrmEnumeration.where(:id => wk.department_id).pluck(:name).first : nil
      location = wk&.location_id.present? ? WkLocation.where(:id => wk.location_id).pluck(:name).first : nil
      lines << [wk&.employee_id, user.firstname, user.lastname, user.login, user.mail, department, location].to_csv
    end
    lines.join
  end

  private
  def load_employee_form_options
    @departments = WkCrmEnumeration.where(:enum_type => 'DEPARTMENT', :active => true).order(:position, :name).to_a
    @positions = WkCrmEnumeration.where(:enum_type => 'PS', :active => true).order(:position, :name).to_a
    @locations = WkLocation.order(:name).to_a
    @managers = User.active.order(:firstname, :lastname).limit(300).to_a
    @logins = User.active.order(:login).limit(300).to_a
    @employment_types = WkUser::EMPLOYMENT_TYPES.map { |t| [l("label_wk_employment_type_#{t}"), t] }
    @job_grades = WkCrmEnumeration.where(:enum_type => 'JG', :active => true).order(:position, :name).pluck(:name, :id)
    @cost_centers = WkCrmEnumeration.where(:enum_type => 'CC', :active => true).order(:position, :name).pluck(:name, :id)
    @legal_entities = WkCrmEnumeration.where(:enum_type => 'LE', :active => true).order(:position, :name).pluck(:name, :id)
  end

  def parse_employee_date(value)
    return nil if value.blank?
    Date.parse(value.to_s)
  rescue ArgumentError
    nil
  end



  def load_employment_options
    @employment_types = WkUser::EMPLOYMENT_TYPES.map { |t| [l("label_wk_employment_type_#{t}"), t] }
    @job_grades = WkCrmEnumeration.where(enum_type: 'JG', active: true).order(:position, :name).pluck(:name, :id)
    @cost_centers = WkCrmEnumeration.where(enum_type: 'CC', active: true).order(:position, :name).pluck(:name, :id)
    @legal_entities = WkCrmEnumeration.where(enum_type: 'LE', active: true).order(:position, :name).pluck(:name, :id)
    @departments = WkCrmEnumeration.where(enum_type: 'DP', active: true).order(:position, :name).pluck(:name, :id)
    @positions = WkCrmEnumeration.where(enum_type: 'PS', active: true).order(:position, :name).pluck(:name, :id)
    @locations = WkLocation.order(:name).pluck(:name, :id)
    @managers = User.active.order(:firstname, :lastname).limit(500).pluck(:firstname, :lastname, :id)
                    .map { |f, l, i| ["#{f} #{l}".strip, i] }
  end

	def set_filter_session
		@filters = [:group_id, :name, :status]
		super(@filters)
  end

  def get_filter(key)
    return session[controller_name] && session[controller_name][key]
  end

	def check_perm_and_redirect
		@user = User.find_by(id: params[:id] || "")
		unless validateERPPermission('A_EMP') && @user.present?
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


  # Options for the ERPmine fieldset of the employee edit form.
  def load_employee_edit_options
    @marital_types = WkCrmEnumeration.where(:enum_type => 'MS', :active => true).order(:position, :name).pluck(:name, :id)
    @emergency_types = WkCrmEnumeration.where(:enum_type => 'EC', :active => true).order(:position, :name).pluck(:name, :id)
    @dept_sections = WkCrmEnumeration.where(:enum_type => 'DS', :active => true).order(:position, :name).pluck(:name, :id)
    @legal_entities = WkCrmEnumeration.where(:enum_type => 'LE', :active => true).order(:position, :name).pluck(:name, :id)
    @permitted_locations = WkLocation.order(:name).pluck(:name, :id)
    @shifts = WkShift.order(:name).pluck(:name, :id)
    @roles = Role.order(:position, :name).pluck(:name, :id)
    @currencies = employee_currency_list
  end

  def employee_currency_list
    default_currencies = '$, €, £, ₹, ¥, 円, ₩, CHF, DKK, Ft, Rp, kr, R$, руб., Kč, kn, zł, RM, ฿, A$, C$, SGD'
    saved_currencies = Setting.plugin_redmine_wktime['wktime_custom_currencies'].to_s
    (default_currencies + ',' + saved_currencies).split(',').map(&:strip).reject(&:empty?).uniq
  end

  # The ERPmine employee record keeps fields the scraped form does not show; the
  # edit form carries them in its own fieldset. account_number / tax_id / ss_id
  # are encrypted, so they are only replaced when a new value is typed in.
  def apply_employee_legacy_fields(wk_user, attrs)
    wk_user.bank_name = attrs[:bank_name].to_s.strip.presence if attrs.key?(:bank_name)
    wk_user.bank_code = attrs[:bank_code].to_s.strip.presence if attrs.key?(:bank_code)
    wk_user.account_number = attrs[:account_number].to_s.strip if attrs[:account_number].present?
    wk_user.tax_id = attrs[:tax_id].to_s.strip if attrs[:tax_id].present?
    wk_user.ss_id = attrs[:ss_id].to_s.strip if attrs[:ss_id].present?
    wk_user.retirement_account = attrs[:retirement_account].to_s.strip.presence if attrs.key?(:retirement_account)
    wk_user.state_insurance = attrs[:state_insurance].to_s.strip.presence if attrs.key?(:state_insurance)
    wk_user.birth_date = parse_employee_date(attrs[:birth_date]) if attrs.key?(:birth_date)
    wk_user.gender = attrs[:gender].presence if attrs.key?(:gender)
    wk_user.marital_id = attrs[:marital_id].presence if attrs.key?(:marital_id)
    wk_user.emerg_type_id = attrs[:emerg_type_id].presence if attrs.key?(:emerg_type_id)
    wk_user.dept_section_id = attrs[:dept_section_id].presence if attrs.key?(:dept_section_id)
    wk_user.perm_location = attrs[:perm_location].presence if attrs.key?(:perm_location)
    wk_user.role_id = attrs[:role_id].presence if attrs.key?(:role_id)
    wk_user.shift_id = attrs[:shift_id].presence if attrs.key?(:shift_id)
    wk_user.is_schedulable = to_boolean(attrs[:is_schedulable]) if attrs.key?(:is_schedulable)
    wk_user.auto_approve_device = to_boolean(attrs[:auto_approve_device]) if attrs.key?(:auto_approve_device)
    wk_user.allow_multi_device = to_boolean(attrs[:allow_multi_device]) if attrs.key?(:allow_multi_device)
    wk_user.id1 = attrs[:id1].to_s.strip.presence if attrs.key?(:id1)
    wk_user.id2 = attrs[:id2].to_s.strip.presence if attrs.key?(:id2)
    wk_user.id3 = attrs[:id3].to_s.strip.presence if attrs.key?(:id3)
    wk_user.custom_number1 = attrs[:custom_number1].presence if attrs.key?(:custom_number1)
    wk_user.custom_number2 = attrs[:custom_number2].presence if attrs.key?(:custom_number2)
    wk_user.custom_date1 = parse_employee_date(attrs[:custom_date1]) if attrs.key?(:custom_date1)
    wk_user.custom_date2 = parse_employee_date(attrs[:custom_date2]) if attrs.key?(:custom_date2)
    wk_user.notes = attrs[:notes].to_s.presence if attrs.key?(:notes)
    wk_user.legal_entity_id = attrs[:legal_entity_id].presence if attrs.key?(:legal_entity_id)
    wk_user.billing_rate = attrs[:billing_rate].presence if attrs.key?(:billing_rate)
    wk_user.billing_currency = attrs[:billing_currency].presence if attrs.key?(:billing_currency)
  end

  def apply_employee_address_fields(address, attrs)
    address.mobile = attrs[:mobile] if attrs.key?(:mobile)
    address.fax = attrs[:fax] if attrs.key?(:fax)
    address.website = attrs[:website] if attrs.key?(:website)
    address.address2 = attrs[:address2] if attrs.key?(:address2)
    address.city = attrs[:city] if attrs.key?(:city)
    address.state = attrs[:state] if attrs.key?(:state)
    address.country = attrs[:country] if attrs.key?(:country)
    address.pin = attrs[:pin] if attrs.key?(:pin)
  end


  def handle_attachments
    result = save_attachments(@user.id, params[:attachments], params[:container_type])
    result.is_a?(String) ? [result] : []
  end

  public

  def directory
    scope = directory_scope
    if request.format.csv?
      send_data directory_csv(scope), :type => 'text/csv', :filename => 'directory.csv'
      return
    end
    @q = params[:q].to_s.strip
    @employee_count = scope.count
    @employee_pages = Paginator.new @employee_count, per_page_option, params["page"]
    @employees = scope.limit(@employee_pages.per_page).offset(@employee_pages.offset).to_a
  end

  # Saves the directory filters as a named view.
  def directory_view_save
    view = WkSavedView.new(:user_id => User.current.id, :view_key => 'directory')
    view.name = params[:view].to_h['name'].to_s.strip
    view.shared = params[:view].to_h['shared'].to_s == '1'
    view.params_json = { :q => params[:q], :department_id => params[:department_id],
                         :location_id => params[:location_id], :status => params[:status],
                         :employment_type => params[:employment_type] }.to_json
    if view.name.blank?
      flash[:error] = l(:error_wk_view_name_required)
    elsif view.save
      flash[:notice] = l(:notice_successful_update)
    else
      flash[:error] = view.errors.full_messages.join('<br>')
    end
    redirect_to action: 'directory'
  end

  def org_chart
    @users = User.active.includes(:wk_user).order(:firstname, :lastname).to_a
    @by_manager = @users.group_by { |u| u.parent_id }
  end

  ORG_ENUM_TYPES = %w[DP PS JG CC].freeze

  # The Organization page (nav entry) renders the scraped organization screen
  # of wkorg#index, so the two entry points cannot drift apart.
  def organization
    @enum_type = params[:org_tab].to_s.presence == 'positions' ? 'PS' : (params[:enum_type].to_s.presence || 'DP')
    @org_tab = { 'DP' => 'departments', 'PS' => 'positions', 'JG' => 'job_grades', 'CC' => 'cost_centers' }.fetch(@enum_type, 'departments')
    @title = l(WkorgController::TITLES[@enum_type]) if WkorgController::TITLES[@enum_type]
    @entries = WkCrmEnumeration.where(:enum_type => @enum_type).order(:position, :name).to_a
    lookup_ids = @entries.flat_map { |e| [e.department_id, e.job_grade_id] }.compact.uniq
    @lookup_names = WkCrmEnumeration.where(:id => lookup_ids).pluck(:id, :name).to_h
    @entry = WkCrmEnumeration.new(:enum_type => @enum_type)
    if @enum_type == 'DP'
      @department_tree = WkOrgTree.build(@entries)
      @department_counts = WkUser.where.not(:department_id => nil).group(:department_id).count
      head_ids = @entries.map(&:head_employee_id).compact.uniq
      @head_names = User.where(:id => head_ids).pluck(:id, :firstname, :lastname)
                        .each_with_object({}) { |(id, first, last), out| out[id] = "#{first} #{last}".strip }
    end
    render :template => 'wkorg/index'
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
