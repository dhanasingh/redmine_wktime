# frozen_string_literal: true

module LoadPatch::SettingsControllerPatch
  def self.included(base)
    base.prepend(self)
  end

  # When the MCP endpoint is switched on with no token yet, a token is generated
  # at the moment the settings are saved. The administrator never has to invent
  # one.
  def plugin
    prepare_ai_api_key if request.post? && params[:id].to_s == 'redmine_wktime'
    super
    return unless request.post? && params[:id].to_s == 'redmine_wktime'
    return unless WktimeMcp.enabled?

    WktimeMcp.ensure_token!
  end

  private

  # The endpoint's API key is never echoed back into the form, so a blank field
  # means "keep the stored key" and a filled one is encrypted before it is
  # written — plugin settings never hold the key in clear text.
  def prepare_ai_api_key
    settings = params[:settings]
    return unless settings.respond_to?(:[]=)

    submitted = settings[:wktime_ai_api_key].to_s.strip
    stored = (Setting.plugin_redmine_wktime.is_a?(Hash) ? Setting.plugin_redmine_wktime : {})['wktime_ai_api_key']
    clear = settings.delete(:wk_ai_api_key_clear).to_s == '1'

    if clear
      settings[:wktime_ai_api_key] = ''
    elsif submitted.empty?
      settings[:wktime_ai_api_key] = stored.to_s
    else
      settings[:wktime_ai_api_key] = WktimeAiSecret.encrypt(submitted)
    end
  end
end
