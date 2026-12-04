require 'json'

class WkWebhook
  def self.dispatch(event_name, payload)
    url_str = (Setting.plugin_redmine_wktime['wktime_crm_webhook_url'] rescue nil).to_s.strip
    return if url_str.empty?

    unless WkSafeHttp.safe_url?(url_str)
      Rails.logger.error("[WkWebhook] blocked non-public webhook URL") if defined?(Rails.logger)
      return
    end

    body = { event: event_name, payload: payload, timestamp: Time.current.iso8601 }.to_json
    WkSafeHttp.post_json(url_str, body)
  rescue StandardError => e
    Rails.logger.error("[WkWebhook] #{e.message}") if defined?(Rails.logger)
  end
end
