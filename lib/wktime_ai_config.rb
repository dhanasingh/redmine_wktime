# frozen_string_literal: true

require_relative 'wktime_ai_secret'

# Applies a parsed MCP configuration document to the plugin settings.
#
# The secrets (the API key, or the OAuth client secret) are encrypted on the way
# in, exactly like the local endpoint's key — plugin settings never hold a
# secret in clear text. The chosen provider becomes Global, because that is the
# way in the document describes.
module WktimeAiConfig
  module_function

  def apply(config)
    values = { 'wktime_ai_provider' => 'global',
               'wktime_ai_mcp_url' => config[:endpoint].to_s,
               'wktime_ai_mcp_timeout' => config[:request_timeout].to_s }

    auth = config[:auth] || {}
    if auth[:kind] == 'oauth'
      values['wktime_ai_mcp_client_id'] = auth[:client_id].to_s
      values['wktime_ai_mcp_client_secret'] = WktimeAiSecret.encrypt(auth[:client_secret].to_s)
      values['wktime_ai_mcp_token_url'] = auth[:token_url].to_s
      values['wktime_ai_mcp_token'] = ''
    else
      values['wktime_ai_mcp_token'] = WktimeAiSecret.encrypt(auth[:api_key].to_s)
      values['wktime_ai_mcp_client_id'] = ''
      values['wktime_ai_mcp_client_secret'] = ''
      values['wktime_ai_mcp_token_url'] = ''
    end

    current = ::Setting.plugin_redmine_wktime.is_a?(Hash) ? ::Setting.plugin_redmine_wktime : {}
    ::Setting.plugin_redmine_wktime = current.merge(values)
    values
  end

  # What the settings page shows before saving: no secret in clear text.
  def preview(config)
    auth = config[:auth] || {}
    { :endpoint => config[:endpoint].to_s,
      :auth_kind => auth[:kind].to_s,
      :api_key_masked => auth[:kind] == 'oauth' ? '—' : mask(auth[:api_key]),
      :client_id => auth[:client_id].to_s,
      :token_url => auth[:token_url].to_s,
      :request_timeout => config[:request_timeout],
      :tools => config[:tools] || [],
      :model => config[:model].to_s,
      :enabled => config[:enabled],
      :chat_enabled => config[:chat_enabled] }
  end

  # Never shows the secret, not even its ends: only that it is there and how
  # long it is.
  def mask(secret)
    text = secret.to_s
    return '' if text.empty?

    "•••••••• (#{text.length} characters)"
  end
end
