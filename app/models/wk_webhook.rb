require 'net/http'
require 'json'

class WkWebhook
  def self.dispatch(event_name, payload)
    url_str = (Setting.plugin_redmine_wktime['wktime_crm_webhook_url'] rescue nil).to_s.strip
    return if url_str.empty?

    uri = URI.parse(url_str)
    http = Net::HTTP.new(uri.host, uri.port)
    http.use_ssl = (uri.scheme == 'https')
    http.open_timeout = 5
    http.read_timeout = 5

    req = Net::HTTP::Post.new(uri.request_uri, 'Content-Type' => 'application/json')
    req.body = { event: event_name, payload: payload, timestamp: Time.current.iso8601 }.to_json
    http.request(req)
  rescue StandardError => e
    Rails.logger.error("[WkWebhook] #{e.message}") if defined?(Rails.logger)
  end
end
