# Outbound HR webhooks and their delivery log.
class WkwebhooksController < WkbaseController
  menu_item :wkattendance
  include WktimeHelper

  before_action :require_login

  def index
    return render_403 unless validateERPPermission('A_EMP')
    @webhooks = WkHrWebhook.order(:name).to_a
    @deliveries = WkHrWebhookDelivery.includes(:webhook).order('id DESC').limit(50).to_a
    @enabled = WkHrWebhook.enabled?
  end

  def new
    return render_403 unless validateERPPermission('A_EMP')
    @webhook = WkHrWebhook.new
  end

  def edit
    return render_403 unless validateERPPermission('A_EMP')
    @webhook = WkHrWebhook.find_by(:id => params[:id])
    render_403 if @webhook.nil?
  end

  def save
    return render_403 unless validateERPPermission('A_EMP')
    webhook = params[:id].present? ? WkHrWebhook.find_by(:id => params[:id]) : WkHrWebhook.new
    return render_403 if webhook.nil?
    webhook.name = params.dig(:webhook, :name).to_s.strip
    webhook.url = params.dig(:webhook, :url).to_s.strip
    secret = params.dig(:webhook, :secret).to_s
    webhook.secret = secret if secret.present?
    webhook.active = params.dig(:webhook, :active).to_s != '0'
    webhook.events = Array(params[:webhook] && params[:webhook][:events]).map(&:to_s)
                     .select { |e| WkHrWebhook::EVENTS.key?(e) }.join("\n")
    webhook.created_by_user_id ||= User.current.id
    if webhook.save
      WkHrAuditLog.record!('webhook.saved', nil, { :webhook => webhook.name })
      flash[:notice] = l(:notice_successful_update)
      redirect_to action: 'index'
    else
      @webhook = webhook
      flash.now[:error] = webhook.errors.full_messages.join('<br>')
      render(action: params[:id].present? ? :edit : :new)
    end
  end

  def destroy
    return render_403 unless validateERPPermission('A_EMP')
    webhook = WkHrWebhook.find_by(:id => params[:id])
    webhook&.destroy
    WkHrAuditLog.record!('webhook.deleted', nil, { :webhook => webhook&.name })
    flash[:notice] = l(:notice_successful_delete)
    redirect_to action: 'index'
  end
end
