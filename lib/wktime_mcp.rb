# frozen_string_literal: true

# Configuration of ERPmine's universal MCP endpoint (Settings -> AI
# Integration). Off by default; when on, any MCP client connects by the
# generated address and token without depending on a specific AI plugin.
module WktimeMcp
  TOKEN_BYTES = 24

  module_function

  def setting(key)
    (::Setting.plugin_redmine_wktime || {})[key]
  rescue StandardError
    nil
  end

  def enabled?
    setting('wktime_mcp_enabled').to_s == '1'
  end

  def token
    setting('wktime_mcp_token').to_s
  end

  # A fresh token without writing it: the settings page fills the token field
  # with it and the form's own save stores it, so one generator serves both
  # the button and the save-time fallback.
  def generate_token
    SecureRandom.hex(TOKEN_BYTES)
  end

  # Enabling the endpoint with no token stored creates one and writes it, so the
  # settings page and the endpoint always carry the same secret.
  def ensure_token!
    value = token
    return value unless value.empty?

    value = generate_token
    current = ::Setting.plugin_redmine_wktime.is_a?(Hash) ? ::Setting.plugin_redmine_wktime : {}
    ::Setting.plugin_redmine_wktime = current.merge('wktime_mcp_token' => value)
    value
  end
end
