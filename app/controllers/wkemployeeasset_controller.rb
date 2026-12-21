class WkemployeeassetController < WkbaseController
  menu_item :wkattendance
  include WktimeHelper

  before_action :require_login
  before_action :check_asset_perm

  def index
    @users = User.active.order(:firstname, :lastname).to_a
    @user = params[:user_id].present? ? User.find_by(:id => params[:user_id]) : nil
    scope = WkEmployeeAsset.includes(:user).recent
    scope = scope.where(:user_id => @user.id) if @user.present?
    @assets = scope.limit(500).to_a
  end

  def save
    user = User.find_by(:id => params[:asset][:user_id])
    if user.nil?
      flash[:error] = l(:notice_not_authorized)
      redirect_to action: 'index'
      return
    end
    asset = params[:id].present? ? WkEmployeeAsset.find_by(:id => params[:id]) : WkEmployeeAsset.new
    if asset.nil?
      render_403
      return
    end
    attrs = params[:asset] || {}
    asset.user_id = user.id
    asset.name = attrs[:name]
    asset.kind = attrs[:kind].presence
    asset.tag = attrs[:tag].presence
    asset.serial_number = attrs[:serial_number]
    asset.issued_on = attrs[:assigned_on].presence || attrs[:issued_on].presence
    asset.returned_on = attrs[:returned_on].presence
    asset.value = attrs[:value].presence
    asset.currency = attrs[:currency].presence
    asset.notes = attrs[:notes]
    asset.created_by_user_id ||= User.current.id
    if asset.save
      flash[:notice] = l(:notice_successful_update)
    else
      flash[:error] = asset.errors.full_messages.join('<br>')
    end
    redirect_to action: 'index', user_id: user.id
  end

  def destroy
    asset = WkEmployeeAsset.find_by(:id => params[:id])
    if asset.nil?
      flash[:error] = l(:notice_not_authorized)
    else
      asset.destroy
      flash[:notice] = l(:notice_successful_delete)
    end
    redirect_to action: 'index', user_id: params[:user_id].presence
  end

  private

  def check_asset_perm
    render_403 unless validateERPPermission('A_EMP') || validateERPPermission('A_ATTEND')
  end
end
