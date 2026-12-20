class WkqualificationController < WkbaseController
  menu_item :wkattendance
  include WktimeHelper

  before_action :require_login
  before_action :check_qualification_perm

  def index
    @users = User.active.order(:firstname, :lastname).to_a
    @user = params[:user_id].present? ? User.find_by(:id => params[:user_id]) : nil
    scope = WkEmployeeQualification.includes(:user).recent
    scope = scope.where(:user_id => @user.id) if @user.present?
    @qualifications = scope.limit(500).to_a
    @names = @users.map { |u| [u.id, u.name] }.to_h
  end

  def save
    user = User.find_by(:id => params[:qualification][:user_id])
    if user.nil?
      flash[:error] = l(:notice_not_authorized)
      redirect_to action: 'index'
      return
    end
    qualification = params[:id].present? ? WkEmployeeQualification.find_by(:id => params[:id]) : WkEmployeeQualification.new
    if qualification.nil?
      render_403
      return
    end
    attrs = params[:qualification] || {}
    qualification.user_id = user.id
    qualification.name = attrs[:name]
    qualification.kind = attrs[:kind].presence || 'certification'
    qualification.institution = attrs[:institution]
    qualification.field_of_study = attrs[:field_of_study]
    qualification.level = attrs[:level]
    qualification.grade = attrs[:grade]
    qualification.registration_number = attrs[:registration_number]
    qualification.issued_on = attrs[:issued_on].presence
    qualification.expires_on = attrs[:expires_on].presence
    qualification.notes = attrs[:notes]
    qualification.created_by_user_id ||= User.current.id
    if qualification.save
      flash[:notice] = l(:notice_successful_update)
    else
      flash[:error] = qualification.errors.full_messages.join('<br>')
    end
    redirect_to action: 'index', user_id: user.id
  end

  def destroy
    qualification = WkEmployeeQualification.find_by(:id => params[:id])
    if qualification.nil?
      flash[:error] = l(:notice_not_authorized)
    else
      qualification.destroy
      flash[:notice] = l(:notice_successful_delete)
    end
    redirect_to action: 'index', user_id: params[:user_id].presence
  end

  private

  def check_qualification_perm
    render_403 unless validateERPPermission('A_EMP') || validateERPPermission('A_ATTEND')
  end
end
