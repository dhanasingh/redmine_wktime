# frozen_string_literal: true

require 'nokogiri'
require 'uri'

# Reads a Sensei MCP configuration document (the <sensei-mcp version="1"> XML)
# so an administrator can paste it instead of retyping the endpoint and token.
#
# The document is untrusted input: a DOCTYPE is refused outright and the parse
# runs strict with network access off, so an external entity cannot read a local
# file or make an outbound request. Nothing is saved here — the caller decides
# what to store, and secrets are encrypted by WktimeAiSecret on the way in.
module WktimeAiConfigXml
  ROOT = 'sensei-mcp'
  SUPPORTED_VERSION = '1'
  DEFAULT_REQUEST_TIMEOUT = 15
  MAX_REQUEST_TIMEOUT = 120
  TOOL_NAMES = %w[ai_chat].freeze

  module_function

  # Answers { :ok => true, :config => { ... }, :warnings => [] } or
  # { :ok => false, :errors => [...] }.
  def parse(source)
    errors = []
    warnings = []
    text = source.to_s.strip
    return failure('The configuration is empty') if text.empty?
    return failure('A DOCTYPE is not allowed in the configuration') if doctype?(text)

    document = load_document(text)
    return failure('The configuration is not valid XML') if document.nil?

    root = document.root
    return failure("The root element must be <#{ROOT}>") if root.nil? || root.name != ROOT

    version = root['version'].to_s.strip
    unless version.empty? || version == SUPPORTED_VERSION
      errors << "Unsupported configuration version: #{version} (only #{SUPPORTED_VERSION} is understood)"
    end
    return failure(*errors) if errors.any?

    server = root.at_xpath('server')
    return failure('The configuration has no <server> element') if server.nil?

    endpoint = text_at(server, 'endpoint')
    return failure('The configuration has no <endpoint>') if endpoint.empty?

    endpoint_error = validate_endpoint(endpoint)
    return failure(endpoint_error) if endpoint_error

    enabled = flag_at(server, 'enabled')
    chat_enabled = flag_at(server, 'chat-enabled')
    warnings << 'The MCP endpoint is switched off in the document (enabled=0)' if enabled == false
    warnings << 'AI chat is switched off in the document (chat-enabled=0)' if chat_enabled == false

    tools = list_at(server, 'tools')
    if chat_enabled != false && tools.any? && !tools.include?('ai_chat')
      warnings << "The document declares tools #{tools.join(', ')} and no ai_chat"
    end

    # Sensei groups the model settings under <provider>, where request-timeout
    # lives; a document with it under <server> is accepted too.
    timeout = timeout_at(server, root.at_xpath('provider'))
    if timeout > 20
      warnings << "request-timeout #{timeout}s is longer than the daily log will wait (10s)"
    end

    auth, auth_errors = parse_auth(root.at_xpath('auth'))
    return failure(*auth_errors) if auth_errors.any?

    config = {
      :version => (version.empty? ? SUPPORTED_VERSION : version),
      :enabled => enabled,
      :chat_enabled => chat_enabled,
      :endpoint => endpoint,
      :protocol_version => text_at(server, 'protocol-version'),
      :tools => tools,
      :request_timeout => timeout,
      :instructions => text_at(server, 'instructions'),
      :model => text_at(root.at_xpath('provider'), 'model'),
      :auth => auth
    }
    { :ok => true, :config => config, :warnings => warnings }
  end

  def parse_auth(node)
    errors = []
    return [nil, ['The configuration has no <auth> element']] if node.nil?

    oauth = node.at_xpath('oauth')
    if oauth
      client_id = text_at(oauth, 'client-id')
      client_secret = text_at(oauth, 'client-secret')
      token_url = text_at(oauth, 'token-url')
      missing = []
      missing << 'client-id' if client_id.empty?
      missing << 'client-secret' if client_secret.empty?
      missing << 'token-url' if token_url.empty?
      unless missing.empty?
        errors << "The <oauth> block is incomplete (missing #{missing.join(', ')})"
      end
      url_error = validate_endpoint(token_url) unless token_url.empty?
      errors << url_error if url_error
      unless errors.any?
        return [{ :kind => 'oauth', :client_id => client_id, :client_secret => client_secret,
                  :token_url => token_url,
                  :grant_type => text_at(oauth, 'grant-type').presence || 'client_credentials',
                  :expires_in => integer_at(oauth, 'expires-in') }, []]
      end
      # An incomplete OAuth block falls through to the API key, if there is one.
      oauth = nil
    end

    # The AI plugin that exports the document writes the credential as <token>;
    # a hand-written one may say <api-key>. Both mean the same bearer token.
    api_key = text_at(node, 'api-key')
    api_key = text_at(node, 'token') if api_key.empty?
    if api_key.empty?
      errors << 'The configuration has no api-key/token and no complete <oauth> block'
      return [nil, errors]
    end

    [{ :kind => 'api_key', :api_key => api_key }, errors]
  end

  def load_document(text)
    document = Nokogiri::XML(text) { |config| config.strict.nonet }
    document
  rescue Nokogiri::XML::SyntaxError
    nil
  end

  def doctype?(text)
    text.include?('<!DOCTYPE') || text.include?('<!ENTITY')
  end

  def validate_endpoint(endpoint)
    uri = URI.parse(endpoint.to_s)
    unless %w[http https].include?(uri.scheme.to_s.downcase) && uri.host.present?
      return "The endpoint must be an http or https address: #{endpoint}"
    end
    return 'The endpoint must not carry credentials in the address' if uri.userinfo.present?

    nil
  rescue URI::InvalidURIError, ArgumentError
    "The endpoint is not a valid address: #{endpoint}"
  end

  # Reads a direct child element's text, or '' when the element is absent.
  def text_at(node, name)
    return '' if node.nil?

    child = node.at_xpath(name)
    child.nil? ? '' : child.text.to_s.strip
  end

  def flag_at(node, name)
    value = text_at(node, name)
    return nil if value.empty?

    !%w[0 false no off].include?(value.downcase)
  end

  def integer_at(node, name)
    value = text_at(node, name)
    value.empty? ? nil : value.to_i
  end

  def timeout_at(*nodes)
    value = nil
    nodes.each do |node|
      value = integer_at(node, 'request-timeout')
      break unless value.nil?
    end
    return DEFAULT_REQUEST_TIMEOUT if value.nil? || value <= 0

    value > MAX_REQUEST_TIMEOUT ? MAX_REQUEST_TIMEOUT : value
  end

  def list_at(node, name)
    text = text_at(node, name).tr("\t\r\n", '   ')
    text.split(',').flat_map { |part| part.split(' ') }.map(&:strip).reject(&:empty?)
  end

  def failure(*messages)
    { :ok => false, :errors => messages.flatten.map(&:to_s) }
  end
end
