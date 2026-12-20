# frozen_string_literal: true

require 'json'
require 'net/http'
require 'uri'
require_relative 'wktime_ai_secret'

# The plugin's MCP client for the AI direction.
#
# ERPmine configures no model, no key and no AI plugin: it calls the `ai_chat`
# tool of an MCP endpoint whose address and token are plugin settings. The AI is
# therefore a service address rather than a plugin the code knows by name, and
# any MCP server that exposes `ai_chat` serves the plugin (Settings -> AI
# Integration).
module WktimeAiMcpClient
  TOOL_NAME = 'ai_chat'
  OPEN_TIMEOUT = 5
  READ_TIMEOUT = 20
  DEFAULT_OAUTH_LIFETIME = 3600

  class Error < StandardError; end

  module_function

  def setting(key)
    (::Setting.plugin_redmine_wktime || {})[key]
  rescue StandardError
    nil
  end

  def url
    setting('wktime_ai_mcp_url').to_s.strip
  end

  # The stored key is encrypted (settings never hold it in clear text).
  def token
    WktimeAiSecret.decrypt(setting('wktime_ai_mcp_token').to_s.strip)
  end

  def client_id
    setting('wktime_ai_mcp_client_id').to_s.strip
  end

  def client_secret
    WktimeAiSecret.decrypt(setting('wktime_ai_mcp_client_secret').to_s.strip)
  end

  def token_url
    setting('wktime_ai_mcp_token_url').to_s.strip
  end

  # OAuth client-credentials (a client id, its secret and the token address)
  # wins over an API key when it is complete.
  def oauth?
    client_id.present? && client_secret.present? && token_url.present?
  end

  def configured?
    url.present? && (oauth? || token.present?)
  end

  def read_timeout
    value = setting('wktime_ai_mcp_timeout').to_i
    value.positive? ? value : READ_TIMEOUT
  end

  # Calls ai_chat and answers { :text => String, :model => String|nil }.
  # Raises WktimeAiMcpClient::Error carrying the server's own message.
  def chat(prompt, system: nil, timeout: nil)
    raise Error, 'The AI endpoint address and token are not configured' unless configured?

    arguments = { 'prompt' => prompt.to_s }
    arguments['system'] = system.to_s if system.present?

    envelope = { 'jsonrpc' => '2.0', 'id' => 1, 'method' => 'tools/call',
                 'params' => { 'name' => TOOL_NAME, 'arguments' => arguments } }
    parse_response(post_json(url, envelope, timeout || read_timeout))
  end

  def post_json(endpoint, payload, timeout, retry_auth: true)
    uri = parse_endpoint(endpoint)
    response = perform_post(uri, payload, timeout)
    # An OAuth token expires: ask for a fresh one once and repeat the call.
    if response && response.code.to_i == 401 && oauth? && retry_auth
      clear_oauth_token
      response = perform_post(uri, payload, timeout)
    end
    response
  end

  def perform_post(uri, payload, timeout)
    http = Net::HTTP.new(uri.host, uri.port)
    http.use_ssl = uri.scheme.to_s.downcase == 'https'
    http.open_timeout = OPEN_TIMEOUT
    http.read_timeout = timeout
    request = Net::HTTP::Post.new(request_uri(uri), headers)
    request.body = JSON.generate(payload)
    http.request(request)
  end

  # The credential travels twice on purpose: an MCP server of another plugin
  # reads the Bearer token (OAuth style), a Redmine MCP endpoint (accept_api_auth)
  # reads X-Redmine-API-Key. A server ignores the header it does not know, so
  # the same field in the settings accepts either kind of token.
  def headers
    if oauth?
      { 'Content-Type' => 'application/json',
        'Accept' => 'application/json',
        'Authorization' => "Bearer #{oauth_token}" }
    else
      { 'Content-Type' => 'application/json',
        'Accept' => 'application/json',
        'Authorization' => "Bearer #{token}",
        'X-Redmine-API-Key' => token }
    end
  end

  # Exchanges the client credentials once and keeps the bearer until shortly
  # before it expires (in-process, keyed by client id).
  def oauth_token
    cached = @oauth_token
    return cached[:token] if cached && cached[:expires_at] > Time.now

    response = post_json_oauth
    raise Error, "The OAuth token request failed: #{response.code}" if response.nil?
    unless response.code.to_i.between?(200, 299)
      raise Error, "The OAuth token request answered HTTP #{response.code}: #{response.body.to_s.truncate(200)}"
    end

    body = parse_json(response.body)
    access = body.is_a?(Hash) ? body['access_token'].to_s : ''
    raise Error, 'The OAuth token request answered no access_token' if access.empty?

    lifetime = body['expires_in'].to_i.positive? ? body['expires_in'].to_i : DEFAULT_OAUTH_LIFETIME
    @oauth_token = { :token => access, :expires_at => Time.now + [lifetime - 60, 30].max }
    access
  end

  def clear_oauth_token
    @oauth_token = nil
  end

  def post_json_oauth
    uri = parse_endpoint(token_url)
    http = Net::HTTP.new(uri.host, uri.port)
    http.use_ssl = uri.scheme.to_s.downcase == 'https'
    http.open_timeout = OPEN_TIMEOUT
    http.read_timeout = OPEN_TIMEOUT
    request = Net::HTTP::Post.new(request_uri(uri),
                                  'Content-Type' => 'application/x-www-form-urlencoded',
                                  'Accept' => 'application/json')
    request.set_form_data('grant_type' => 'client_credentials',
                          'client_id' => client_id,
                          'client_secret' => client_secret)
    http.request(request)
  end

  def parse_endpoint(endpoint)
    uri = URI.parse(endpoint.to_s)
    unless %w[http https].include?(uri.scheme.to_s.downcase) && uri.host.present?
      raise Error, 'The AI endpoint must be an http or https address'
    end
    raise Error, 'The AI endpoint must not carry credentials in the address' if uri.userinfo.present?

    uri
  rescue URI::InvalidURIError, ArgumentError
    raise Error, 'The AI endpoint is not a valid address'
  end

  def request_uri(uri)
    path = uri.path.to_s.empty? ? '/' : uri.path
    uri.query.present? ? "#{path}?#{uri.query}" : path
  end

  def parse_response(response)
    raise Error, 'The AI endpoint answered nothing' if response.nil?

    status = response.code.to_i
    body = response.body.to_s
    unless status.between?(200, 299)
      raise Error, "The AI endpoint answered HTTP #{status}: #{body.truncate(200)}"
    end

    envelope = parse_json(body)
    raise Error, "The AI endpoint did not answer JSON-RPC: #{body.truncate(200)}" unless envelope.is_a?(Hash)

    error = envelope['error']
    if error.is_a?(Hash)
      raise Error, error['message'].to_s.presence || 'The AI endpoint reported an error'
    end

    result = envelope['result']
    raise Error, 'The AI endpoint answered without a result' unless result.is_a?(Hash)

    text = tool_text(result)
    raise Error, text.presence || 'The ai_chat tool answered no text' if result['isError'] == true
    raise Error, 'The ai_chat tool answered no text' if text.blank?

    parse_payload(text)
  end

  def parse_json(text)
    JSON.parse(text.to_s)
  rescue JSON::ParserError
    nil
  end

  # A tool answers content: [{ "type" => "text", "text" => "..." }].
  def tool_text(result)
    content = result['content']
    return '' unless content.is_a?(Array)

    entry = content.find { |item| item.is_a?(Hash) && item['type'].to_s == 'text' }
    entry ? entry['text'].to_s : ''
  end

  # ai_chat answers {"text": ..., "model": ...}; a server that answers plain
  # text is accepted too, with no model to report.
  def parse_payload(text)
    parsed = parse_json(text)
    if parsed.is_a?(Hash) && parsed['text'].present?
      { :text => parsed['text'].to_s, :model => parsed['model'].to_s.presence }
    else
      { :text => text.to_s.strip, :model => nil }
    end
  end
end
