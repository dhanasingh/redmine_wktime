require File.expand_path('../../test_helper', __FILE__)

# The MCP client: JSON-RPC tools/call over HTTP, and nothing about the AI plugin.
class WktimeAiMcpClientTest < ActiveSupport::TestCase
  Response = Struct.new(:code, :body)

  def setup
    @original = Setting.plugin_redmine_wktime.is_a?(Hash) ? Setting.plugin_redmine_wktime : {}
  end

  def teardown
    original = @original
    Setting.define_singleton_method(:plugin_redmine_wktime) { original }
    WktimeAiMcpClient.define_singleton_method(:post_json, @original_post) if @original_post
  end

  def test_not_configured_without_address_or_token
    stub_setting('wktime_ai_mcp_url' => 'https://ai.test/mcp')
    assert_not WktimeAiMcpClient.configured?
    stub_setting('wktime_ai_mcp_token' => 'secret')
    assert_not WktimeAiMcpClient.configured?
    stub_setting('wktime_ai_mcp_url' => 'https://ai.test/mcp', 'wktime_ai_mcp_token' => 'secret')
    assert WktimeAiMcpClient.configured?
  end

  def test_chat_without_configuration_raises
    stub_setting({})
    error = assert_raises(WktimeAiMcpClient::Error) { WktimeAiMcpClient.chat('hi') }
    assert_includes error.message, 'not configured'
  end

  def test_chat_sends_a_tools_call_for_ai_chat
    stub_setting('wktime_ai_mcp_url' => 'https://ai.test/mcp', 'wktime_ai_mcp_token' => 'secret')
    sent = nil
    body = tool_body('{"text":"OK","model":"sensei-small"}')
    stub_post do |_url, payload, _timeout|
      sent = payload
      Response.new('200', body)
    end
    reply = WktimeAiMcpClient.chat('hello', :system => 'be brief')
    assert_equal 'tools/call', sent['method']
    assert_equal 'ai_chat', sent['params']['name']
    assert_equal 'hello', sent['params']['arguments']['prompt']
    assert_equal 'be brief', sent['params']['arguments']['system']
    assert_equal({ :text => 'OK', :model => 'sensei-small' }, reply)
  end

  def test_plain_text_answer_is_accepted_without_a_model
    reply = WktimeAiMcpClient.parse_response(Response.new('200', tool_body('just words')))
    assert_equal({ :text => 'just words', :model => nil }, reply)
  end

  def test_is_error_answer_raises_with_the_tool_message
    body = JSON.generate('jsonrpc' => '2.0', 'id' => 1,
                         'result' => { 'isError' => true,
                                       'content' => [{ 'type' => 'text', 'text' => 'MCP is disabled' }] })
    error = assert_raises(WktimeAiMcpClient::Error) { WktimeAiMcpClient.parse_response(Response.new('200', body)) }
    assert_equal 'MCP is disabled', error.message
  end

  def test_json_rpc_error_raises_with_the_server_message
    body = JSON.generate('jsonrpc' => '2.0', 'id' => 1,
                         'error' => { 'code' => -32602, 'message' => 'Unknown tool: ai_chat' })
    error = assert_raises(WktimeAiMcpClient::Error) { WktimeAiMcpClient.parse_response(Response.new('200', body)) }
    assert_equal 'Unknown tool: ai_chat', error.message
  end

  def test_http_failure_raises_with_the_status
    error = assert_raises(WktimeAiMcpClient::Error) do
      WktimeAiMcpClient.parse_response(Response.new('503', 'unavailable'))
    end
    assert_includes error.message, '503'
  end

  def test_non_json_answer_raises
    error = assert_raises(WktimeAiMcpClient::Error) do
      WktimeAiMcpClient.parse_response(Response.new('200', '<html>login</html>'))
    end
    assert_includes error.message, 'JSON-RPC'
  end

  def test_empty_answer_raises
    body = JSON.generate('jsonrpc' => '2.0', 'id' => 1, 'result' => { 'content' => [] })
    error = assert_raises(WktimeAiMcpClient::Error) { WktimeAiMcpClient.parse_response(Response.new('200', body)) }
    assert_includes error.message, 'no text'
  end

  def test_the_token_is_sent_as_bearer_and_as_a_redmine_api_key
    stub_setting('wktime_ai_mcp_url' => 'https://ai.test/mcp', 'wktime_ai_mcp_token' => 'secret')
    headers = WktimeAiMcpClient.headers
    assert_equal 'Bearer secret', headers['Authorization']
    assert_equal 'secret', headers['X-Redmine-API-Key']
    assert_equal 'application/json', headers['Content-Type']
  end

  def test_an_oauth_client_is_configured_without_an_api_key
    stub_setting('wktime_ai_mcp_url' => 'https://ai.test/mcp',
                 'wktime_ai_mcp_client_id' => 'client-1',
                 'wktime_ai_mcp_client_secret' => WktimeAiSecret.encrypt('secret-1'),
                 'wktime_ai_mcp_token_url' => 'https://ai.test/sensei_mcp/token')
    assert WktimeAiMcpClient.oauth?
    assert WktimeAiMcpClient.configured?
    assert_equal 'secret-1', WktimeAiMcpClient.client_secret
  end

  def test_oauth_wins_over_an_api_key_in_the_headers
    stub_setting('wktime_ai_mcp_url' => 'https://ai.test/mcp', 'wktime_ai_mcp_token' => 'api-key',
                 'wktime_ai_mcp_client_id' => 'client-1',
                 'wktime_ai_mcp_client_secret' => WktimeAiSecret.encrypt('secret-1'),
                 'wktime_ai_mcp_token_url' => 'https://ai.test/sensei_mcp/token')
    WktimeAiMcpClient.define_singleton_method(:oauth_token) { 'bearer-1' }
    headers = WktimeAiMcpClient.headers
    assert_equal 'Bearer bearer-1', headers['Authorization']
    assert_nil headers['X-Redmine-API-Key']
  ensure
    WktimeAiMcpClient.singleton_class.send(:remove_method, :oauth_token)
  end

  def test_read_timeout_comes_from_the_setting
    stub_setting('wktime_ai_mcp_timeout' => '15')
    assert_equal 15, WktimeAiMcpClient.read_timeout
    stub_setting('wktime_ai_mcp_timeout' => '')
    assert_equal WktimeAiMcpClient::READ_TIMEOUT, WktimeAiMcpClient.read_timeout
  end

  def test_endpoint_must_be_http_and_carry_no_credentials
    assert_raises(WktimeAiMcpClient::Error) { WktimeAiMcpClient.parse_endpoint('ftp://ai.test/mcp') }
    assert_raises(WktimeAiMcpClient::Error) { WktimeAiMcpClient.parse_endpoint('https://user:pw@ai.test/mcp') }
    assert_raises(WktimeAiMcpClient::Error) { WktimeAiMcpClient.parse_endpoint('not a url') }
    assert_equal 'ai.test', WktimeAiMcpClient.parse_endpoint('https://ai.test/mcp').host
  end

  private

  def stub_setting(values)
    original = @original
    merged = original.merge('wktime_ai_provider' => 'auto',
                            'wktime_ai_mcp_url' => '', 'wktime_ai_mcp_token' => '',
                            'wktime_ai_mcp_timeout' => '', 'wktime_ai_mcp_client_id' => '',
                            'wktime_ai_mcp_client_secret' => '',
                            'wktime_ai_mcp_token_url' => '').merge(values)
    Setting.define_singleton_method(:plugin_redmine_wktime) { merged }
  end

  def stub_post(&block)
    @original_post ||= WktimeAiMcpClient.method(:post_json)
    WktimeAiMcpClient.define_singleton_method(:post_json, &block)
  end

  def tool_body(text)
    JSON.generate('jsonrpc' => '2.0', 'id' => 1,
                  'result' => { 'isError' => false,
                                'content' => [{ 'type' => 'text', 'text' => text }] })
  end
end
