# frozen_string_literal: true

class WkaitestController < WkbaseController
  menu_item :wkcrmenumeration
  include WktimeHelper

  before_action :require_login
  before_action :require_admin_perm

  # Runs a real, minimal round-trip against the configured AI endpoint and
  # returns the result as JSON so the settings page can show it inline.
  def verify
    result = WktimeAiBridge.verify
    result[:statuses] = WktimeAiBridge.statuses
    result[:selected] = WktimeAiBridge.selected_setting.presence || 'auto'
    render :json => result
  rescue StandardError => e
    render :json => { :ok => false, :error => "#{e.class}: #{e.message}" }, :status => :unprocessable_entity
  end

  # Read-only diagnostics: the AI endpoint state and how many ERPmine endpoints
  # are registered with redmine_mcp.
  def diagnostics
    render :json => {
      :selected => WktimeAiBridge.selected_setting.presence || 'auto',
      :statuses => WktimeAiBridge.statuses,
      :provider => WktimeAiBridge.provider_name,
      :mcp => WktimeAiBridge.mcp_status
    }
  end

  # Reads a Sensei MCP configuration document pasted by the administrator.
  # Without :apply it only answers what the document says (secrets masked); with
  # :apply it writes the parsed values into the plugin settings.
  def ai_config
    parsed = WktimeAiConfigXml.parse(params[:xml])
    unless parsed[:ok]
      return render :json => { :ok => false, :errors => parsed[:errors] }, :status => :unprocessable_entity
    end

    config = parsed[:config]
    answer = { :ok => true, :warnings => parsed[:warnings], :preview => WktimeAiConfig.preview(config) }
    if params[:apply].to_s == '1' && User.current.admin?
      WktimeAiConfig.apply(config)
      answer[:applied] = true
    end
    render :json => answer
  rescue StandardError => e
    render :json => { :ok => false, :errors => ["#{e.class}: #{e.message}"] }, :status => :unprocessable_entity
  end

  private

  def require_admin_perm
    render_403 unless validateERPPermission('A_EMP') || User.current.admin?
  end
end
