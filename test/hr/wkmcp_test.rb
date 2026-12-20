require_relative '../wktime_test_helper'

# The ERPmine MCP endpoint: JSON-RPC 2.0 over POST, off until enabled,
# token-checked and read-only. Mirrors the universal MCP access of the Agile
# Redmine plugin so any MCP client connects by URL + token.
class WkmcpTest < WktimePagesTestCase
  def setup
    @previous = Setting.plugin_redmine_wktime
    @token = 'test-mcp-token-1234'
    set_mcp(true, @token)
  end

  def teardown
    Setting.plugin_redmine_wktime = @previous || {}
  end

  def set_mcp(enabled, token)
    current = Setting.plugin_redmine_wktime.is_a?(Hash) ? Setting.plugin_redmine_wktime : {}
    Setting.plugin_redmine_wktime = current.merge(
      'wktime_mcp_enabled' => enabled ? '1' : '0',
      'wktime_mcp_token' => token
    )
  end

  def rpc(method, params = {}, token: @token)
    headers = { 'CONTENT_TYPE' => 'application/json', 'ACCEPT' => 'application/json' }
    headers['HTTP_AUTHORIZATION'] = "Bearer #{token}" if token
    post '/wk_mcp',
         :params => { :jsonrpc => '2.0', :id => 1, :method => method, :params => params }.to_json,
         :headers => headers
  end

  test 'the disabled endpoint answers forbidden' do
    set_mcp(false, @token)

    rpc('tools/list')

    assert_response :forbidden
    assert_equal(-32000, JSON.parse(response.body)['error']['code'])
  end

  test 'a missing or wrong token is unauthorized' do
    rpc('tools/list', {}, :token => 'nope')
    assert_response :unauthorized

    rpc('tools/list', {}, :token => nil)
    assert_response :unauthorized
  end

  test 'the header alternative carries the token too' do
    post '/wk_mcp',
         :params => { :jsonrpc => '2.0', :id => 1, :method => 'ping' }.to_json,
         :headers => { 'CONTENT_TYPE' => 'application/json',
                       'HTTP_X_ERPMINE_MCP_TOKEN' => @token }
    assert_response :success
    assert_equal({}, JSON.parse(response.body)['result'])
  end

  test 'initialize answers server info' do
    rpc('initialize', { 'protocolVersion' => '2025-06-18' })

    assert_response :success
    result = JSON.parse(response.body)['result']
    assert_equal 'ERPmine Redmine plugin', result['serverInfo']['name']
    assert result['capabilities'].key?('tools')
  end

  test 'tools list names every read-only tool' do
    rpc('tools/list')

    names = JSON.parse(response.body)['result']['tools'].map { |tool| tool['name'] }
    assert_includes names, 'erpmine_dashboard_metrics'
    assert_includes names, 'erpmine_employees'
    assert_includes names, 'erpmine_leave_requests'
    assert_includes names, 'erpmine_payroll_summary'
  end

  test 'tools call answers dashboard metrics' do
    rpc('tools/call', { 'name' => 'erpmine_dashboard_metrics',
                        'arguments' => { 'from' => (Date.current - 7).iso8601,
                                         'to' => Date.current.iso8601 } })

    assert_response :success
    result = JSON.parse(response.body)['result']
    payload = JSON.parse(result['content'].first['text'])
    assert payload.key?('headcount')
    assert payload.key?('pending_leave_requests')
    assert_equal false, result['isError']
  end

  test 'tools call answers employees' do
    create_test_user('mcp_emp', false, 'E-MCP-1')

    rpc('tools/call', { 'name' => 'erpmine_employees',
                        'arguments' => { 'query' => 'mcp_emp' } })

    payload = JSON.parse(JSON.parse(response.body)['result']['content'].first['text'])
    row = payload['employees'].find { |employee| employee['login'] == 'mcp_emp' }
    assert_not_nil row
    assert_equal 'E-MCP-1', row['employee_number']
  end

  test 'tools call answers leave requests' do
    rpc('tools/call', { 'name' => 'erpmine_leave_requests', 'arguments' => {} })

    payload = JSON.parse(JSON.parse(response.body)['result']['content'].first['text'])
    assert_kind_of Integer, payload['count']
    assert_kind_of Array, payload['leave_requests']
  end

  test 'an unknown tool is a json rpc error' do
    rpc('tools/call', { 'name' => 'nope', 'arguments' => {} })

    assert_equal(-32602, JSON.parse(response.body)['error']['code'])
  end

  test 'a notification gets no body' do
    post '/wk_mcp',
         :params => { :jsonrpc => '2.0', :method => 'notifications/initialized' }.to_json,
         :headers => { 'CONTENT_TYPE' => 'application/json',
                       'HTTP_AUTHORIZATION' => "Bearer #{@token}" }

    assert_response :accepted
  end

  test 'a get answers method not allowed' do
    get '/wk_mcp'
    assert_response :method_not_allowed
  end

  test 'a batch request answers one entry per call' do
    headers = { 'CONTENT_TYPE' => 'application/json', 'ACCEPT' => 'application/json',
                'HTTP_AUTHORIZATION' => "Bearer #{@token}" }
    body = [
      { :jsonrpc => '2.0', :id => 1, :method => 'ping' },
      { :jsonrpc => '2.0', :id => 2, :method => 'tools/list' }
    ].to_json
    post '/wk_mcp', :params => body, :headers => headers

    assert_response :success
    answers = JSON.parse(response.body)
    assert_equal 2, answers.size
    assert_equal [1, 2], answers.map { |answer| answer['id'] }
  end

  test 'the settings page shows the mcp box and its address' do
    ensure_builtin_groups
    admin = create_test_user('mcp_admin', true)
    sign_in(admin)

    get '/settings/plugin/redmine_wktime'

    assert_response :success
    assert_includes response.body, 'settings[wktime_mcp_enabled]'
    assert_includes response.body, 'settings[wktime_mcp_token]'
    assert_includes response.body, '/wk_mcp'
    assert_includes response.body, 'wk_mcp_generate_token'
  end

  test 'the token generator answers an admin and refuses a non-admin' do
    ensure_builtin_groups
    sign_in(create_test_user('mcp_token_admin', true))
    post '/wk_mcp/token', :xhr => true
    assert_response :success
    token = JSON.parse(response.body)['token']
    assert_equal 48, token.length

    delete '/logout'
    sign_in(create_test_user('mcp_token_user', false))
    post '/wk_mcp/token', :xhr => true
    assert_response :forbidden
  end

  test 'saving the settings with mcp enabled generates a token' do
    ensure_builtin_groups
    sign_in(create_test_user('mcp_save_admin', true))

    post '/settings/plugin/redmine_wktime',
         :params => { :settings => { 'wktime_mcp_enabled' => '1', 'wktime_mcp_token' => '' } }

    assert_response :redirect
    assert_equal 48, WktimeMcp.token.length
  end
end
