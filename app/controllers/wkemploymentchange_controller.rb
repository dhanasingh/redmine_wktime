class WkemploymentchangeController < WkbaseController
  menu_item :wkattendance
  include WktimeHelper

  before_action :require_login
  before_action :check_change_perm

  def index
    @users = User.active.order(:firstname, :lastname).to_a
    @user = params[:user_id].present? ? User.find_by(:id => params[:user_id]) : nil
    scope = WkEmploymentChange.includes(:user, :created_by).recent
    scope = scope.where(:user_id => @user.id) if @user.present?
    if params[:from].present? && params[:to].present?
      from = params[:from].to_date rescue nil
      to = params[:to].to_date rescue nil
      scope = scope.between(from, to) if from.present? && to.present?
    end
    @changes = scope.limit(500).to_a
    @field_options = WkEmploymentChange::FIELDS.map { |f| [l("label_wk_employment_change_#{f}"), f] }
  end

  def save
    user = User.find_by(:id => params[:change][:user_id])
    if user.nil?
      flash[:error] = l(:notice_not_authorized)
      redirect_to action: 'index'
      return
    end
    change = WkEmploymentChange.new
    attrs = params[:change] || {}
    change.user_id = user.id
    change.effective_from = attrs[:effective_from].presence || Date.current
    change.field_name = attrs[:field_name].presence || 'department'
    change.old_value = attrs[:old_value]
    change.new_value = attrs[:new_value]
    change.reason = attrs[:reason]
    change.note = attrs[:note]
    change.created_by_user_id = User.current.id
    if change.save
      flash[:notice] = l(:notice_successful_update)
    else
      flash[:error] = change.errors.full_messages.join('<br>')
    end
    redirect_to action: 'index', user_id: user.id
  end

  def destroy
    change = WkEmploymentChange.find_by(:id => params[:id])
    if change.nil?
      flash[:error] = l(:notice_not_authorized)
    else
      change.destroy
      flash[:notice] = l(:notice_successful_delete)
    end
    redirect_to action: 'index', user_id: params[:user_id].presence
  end

  private

  def check_change_perm
    render_403 unless validateERPPermission('A_EMP') || validateERPPermission('A_ATTEND')
  end
end
