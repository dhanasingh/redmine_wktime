# frozen_string_literal: true

class WkaitestController < WkbaseController
  menu_item :wkcrmenumeration
  include WktimeHelper

  before_action :require_login
  before_action :require_admin_perm

  # Runs a real, minimal round-trip against the configured AI provider and
  # returns the result as JSON so the settings page can show it inline.
  def verify
    result = WktimeAiBridge.verify
    result[:statuses] = WktimeAiBridge.statuses
    result[:selected] = WktimeAiBridge.selected_setting.presence || 'auto'
    render :json => result
  rescue StandardError => e
    render :json => { :ok => false, :error => "#{e.class}: #{e.message}" }, :status => :unprocessable_entity
  end

  # Read-only diagnostics: which plugins are present and how many ERPmine
  # endpoints are registered with redmine_mcp.
  def diagnostics
    render :json => {
      :selected => WktimeAiBridge.selected_setting.presence || 'auto',
      :statuses => WktimeAiBridge.statuses,
      :provider => WktimeAiBridge.provider&.to_s,
      :mcp => WktimeAiBridge.mcp_status
    }
  end

  private

  def require_admin_perm
    render_403 unless validateERPPermission('A_EMP') || User.current.admin?
  end
end
