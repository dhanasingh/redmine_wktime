# frozen_string_literal: true

require 'json'
require 'net/http'
require 'uri'
require_relative 'wktime_ai_secret'

# ERPmine's own ("local") AI endpoint: any OpenAI-compatible
# /chat/completions service — no plugin, no provider branch, one contract.
#
# This is the path for an installation without a global AI (or one that wants
# ERPmine on its own model): the address, the model and an optional API key are
# plugin settings, and the key is stored encrypted (WktimeAiSecret).
module WktimeAiLocalClient
  OPEN_TIMEOUT = 5
  READ_TIMEOUT = 30
  CHAT_PATH = '/chat/completions'

  class Error < StandardError; end

  module_function

  def setting(key)
    (::Setting.plugin_redmine_wktime || {})[key]
  rescue StandardError
    nil
  end

  def url
    setting('wktime_ai_url').to_s.strip
  end

  def api_key
    WktimeAiSecret.decrypt(setting('wktime_ai_api_key').to_s.strip)
  end

  def model
    setting('wktime_ai_model').to_s.strip
  end

  # A key is optional: a local server (Ollama, LM Studio) usually needs none.
  def configured?
    url.present? && model.present?
  end

  def endpoint_url
    base = url.sub(%r{/+\z}, '')
    base.end_with?(CHAT_PATH) ? base : "#{base}#{CHAT_PATH}"
  end

  # Calls the chat endpoint and answers { :text => String, :model => String|nil }.
  def chat(prompt, system: nil, timeout: READ_TIMEOUT)
    raise Error, 'The local AI endpoint and model are not configured' unless configured?

    messages = []
    messages << { 'role' => 'system', 'content' => system.to_s } if system.present?
    messages << { 'role' => 'user', 'content' => prompt.to_s }
    payload = { 'model' => model, 'messages' => messages, 'stream' => false }
    parse_response(post_json(endpoint_url, payload, timeout))
  end

  def post_json(endpoint, payload, timeout)
    uri = parse_endpoint(endpoint)
    http = Net::HTTP.new(uri.host, uri.port)
    http.use_ssl = uri.scheme.to_s.downcase == 'https'
    http.open_timeout = OPEN_TIMEOUT
    http.read_timeout = timeout
    headers = { 'Content-Type' => 'application/json', 'Accept' => 'application/json' }
    headers['Authorization'] = "Bearer #{api_key}" if api_key.present?
    request = Net::HTTP::Post.new(request_uri(uri), headers)
    request.body = JSON.generate(payload)
    http.request(request)
  end

  def parse_endpoint(endpoint)
    uri = URI.parse(endpoint.to_s)
    unless %w[http https].include?(uri.scheme.to_s.downcase) && uri.host.present?
      raise Error, 'The local AI endpoint must be an http or https address'
    end
    raise Error, 'The local AI endpoint must not carry credentials in the address' if uri.userinfo.present?

    uri
  rescue URI::InvalidURIError, ArgumentError
    raise Error, 'The local AI endpoint is not a valid address'
  end

  def request_uri(uri)
    path = uri.path.to_s.empty? ? '/' : uri.path
    uri.query.present? ? "#{path}?#{uri.query}" : path
  end

  def parse_response(response)
    raise Error, 'The local AI endpoint answered nothing' if response.nil?

    status = response.code.to_i
    body = response.body.to_s
    envelope = parse_json(body)
    unless status.between?(200, 299)
      message = envelope.is_a?(Hash) ? error_message(envelope) : nil
      raise Error, "The local AI endpoint answered HTTP #{status}: #{message.presence || body.truncate(200)}"
    end
    raise Error, "The local AI endpoint did not answer JSON: #{body.truncate(200)}" unless envelope.is_a?(Hash)

    message = error_message(envelope)
    raise Error, message if message.present?

    content = answer_text(envelope)
    raise Error, 'The local AI endpoint answered no text' if content.blank?

    { :text => content, :model => envelope['model'].to_s.presence }
  end

  def parse_json(text)
    JSON.parse(text.to_s)
  rescue JSON::ParserError
    nil
  end

  def error_message(envelope)
    error = envelope['error']
    if error.is_a?(Hash)
      error['message'].to_s
    else
      error.to_s
    end
  end

  def answer_text(envelope)
    choices = envelope['choices']
    return '' unless choices.is_a?(Array)

    first = choices.find { |choice| choice.is_a?(Hash) }
    message = first && first['message']
    return '' unless message.is_a?(Hash)

    message['content'].to_s
  end
end
