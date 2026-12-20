# frozen_string_literal: true

# ERPmine's MCP endpoint: JSON-RPC 2.0 over POST, so any MCP client (an AI
# plugin, a desktop assistant, a script) can list and call the plugin's
# read-only tools. Off unless the administrator enables it, and every call
# carries the generated token in an Authorization: Bearer header.
class WkmcpController < ApplicationController
  skip_before_action :check_if_login_required
  skip_before_action :verify_authenticity_token

  PROTOCOL_VERSION = '2025-06-18'
  SERVER_NAME = 'ERPmine Redmine plugin'

  def handle
    return render_rpc_error(nil, -32000, 'the MCP endpoint is disabled', :forbidden) unless WktimeMcp.enabled?
    return render_rpc_error(nil, -32001, 'invalid or missing token', :unauthorized) unless token_valid?

    message = parsed_body
    if message.nil?
      return render_rpc_error(nil, -32700, 'the request body is not valid JSON', :bad_request)
    end

    if message.is_a?(Array)
      answers = message.filter_map { |entry| process_message(entry) }
      return head(:accepted) if answers.empty?

      return render :json => answers
    end

    answer = process_message(message)
    return head(:accepted) if answer.nil?

    render :json => answer
  end

  # A browser GET has nothing to show; the endpoint answers POST only.
  def show
    render :json => { :error => 'use POST with a JSON-RPC 2.0 body' }, :status => :method_not_allowed
  end

  private

  def process_message(entry)
    return error_object(nil, -32600, 'a request must be an object') unless entry.is_a?(Hash)

    id = entry['id']
    method = entry['method'].to_s
    params = entry['params'].is_a?(Hash) ? entry['params'] : {}

    return nil if method.start_with?('notifications/')

    case method
    when 'initialize'
      { :jsonrpc => '2.0', :id => id,
        :result => { :protocolVersion => PROTOCOL_VERSION,
                     :capabilities => { :tools => { :listChanged => false } },
                     :serverInfo => { :name => SERVER_NAME, :version => plugin_version } } }
    when 'ping'
      { :jsonrpc => '2.0', :id => id, :result => {} }
    when 'tools/list'
      { :jsonrpc => '2.0', :id => id, :result => { :tools => WktimeMcp::Tools.definitions } }
    when 'tools/call'
      call_tool(id, params)
    else
      error_object(id, -32601, "unknown method #{method}")
    end
  end

  def call_tool(id, params)
    name = params['name'].to_s
    return error_object(id, -32602, "unknown tool #{name}") unless WktimeMcp::Tools::TOOLS.key?(name)

    begin
      result = WktimeMcp::Tools.call(name, params['arguments'])
      { :jsonrpc => '2.0', :id => id,
        :result => { :content => [{ :type => 'text', :text => JSON.generate(result) }],
                     :isError => result.is_a?(Hash) && result.key?(:error) } }
    rescue StandardError => e
      error_object(id, -32603, "tool #{name} failed: #{e.class}: #{e.message}")
    end
  end

  def error_object(id, code, message)
    { :jsonrpc => '2.0', :id => id, :error => { :code => code, :message => message } }
  end

  def render_rpc_error(id, code, message, status)
    render :json => error_object(id, code, message), :status => status
  end

  def plugin_version
    Redmine::Plugin.find(:redmine_wktime).version.to_s
  rescue StandardError
    ''
  end

  def parsed_body
    raw = request.raw_post.to_s
    return nil if raw.strip.empty?

    JSON.parse(raw)
  rescue JSON::ParserError
    nil
  end

  def token_valid?
    expected = WktimeMcp.token
    given = bearer_token
    return false if expected.empty? || given.empty?

    secure_compare(expected, given)
  end

  def bearer_token
    header = request.headers['Authorization'].to_s
    return header.split(' ', 2)[1].to_s.strip if header.start_with?('Bearer ')

    request.headers['X-Erpmine-MCP-Token'].to_s.strip.presence || params[:token].to_s.strip
  end

  def secure_compare(left, right)
    return false unless left.bytesize == right.bytesize

    result = 0
    left.each_byte.with_index { |byte, index| result |= byte ^ right.getbyte(index) }
    result.zero?
  end
end
