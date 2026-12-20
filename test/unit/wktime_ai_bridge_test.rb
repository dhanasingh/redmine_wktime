require File.expand_path('../../test_helper', __FILE__)

# The AI door: a global way in (an MCP endpoint, ai_chat) and a local one
# (ERPmine's own OpenAI-compatible endpoint). No AI plugin is named.
class WktimeAiBridgeTest < ActiveSupport::TestCase
  def setup
    @original = Setting.plugin_redmine_wktime.is_a?(Hash) ? Setting.plugin_redmine_wktime : {}
    stub_setting({})
  end

  def teardown
    restore_setting
    restore_client(WktimeAiMcpClient, :chat, @original_mcp_chat)
    restore_client(WktimeAiLocalClient, :chat, @original_local_chat)
  end

  def test_disabled_never_returns_a_provider
    stub_setting('wktime_ai_provider' => 'disabled', 'wktime_ai_mcp_url' => 'https://ai.test/mcp',
                 'wktime_ai_mcp_token' => 'secret')
    assert_nil WktimeAiBridge.provider
    assert_not WktimeAiBridge.available?
  end

  def test_nothing_configured_returns_no_provider
    assert_nil WktimeAiBridge.provider
    assert_not WktimeAiBridge.available?
  end

  def test_global_endpoint_is_used_when_configured
    stub_setting('wktime_ai_mcp_url' => 'https://ai.test/mcp', 'wktime_ai_mcp_token' => 'secret')
    assert_equal :global, WktimeAiBridge.provider
    assert WktimeAiBridge.available?
  end

  def test_local_endpoint_is_used_when_it_is_the_only_one
    stub_setting('wktime_ai_url' => 'http://localhost:11434/v1', 'wktime_ai_model' => 'llama3.1')
    assert_equal :local, WktimeAiBridge.provider
  end

  def test_global_wins_over_local_in_auto
    stub_setting('wktime_ai_mcp_url' => 'https://ai.test/mcp', 'wktime_ai_mcp_token' => 'secret',
                 'wktime_ai_url' => 'http://localhost:11434/v1', 'wktime_ai_model' => 'llama3.1')
    assert_equal :global, WktimeAiBridge.provider
  end

  def test_local_can_be_selected_explicitly
    stub_setting('wktime_ai_provider' => 'local',
                 'wktime_ai_mcp_url' => 'https://ai.test/mcp', 'wktime_ai_mcp_token' => 'secret',
                 'wktime_ai_url' => 'http://localhost:11434/v1', 'wktime_ai_model' => 'llama3.1')
    assert_equal :local, WktimeAiBridge.provider
  end

  def test_global_selected_but_not_configured_returns_nil
    stub_setting('wktime_ai_provider' => 'global',
                 'wktime_ai_url' => 'http://localhost:11434/v1', 'wktime_ai_model' => 'llama3.1')
    assert_nil WktimeAiBridge.provider
  end

  def test_statuses_report_both_ways_in
    stub_setting('wktime_ai_mcp_url' => 'https://ai.test/mcp',
                 'wktime_ai_url' => 'http://localhost:11434/v1', 'wktime_ai_model' => 'llama3.1')
    statuses = WktimeAiBridge.statuses
    assert_equal %w[global local], statuses.map { |s| s[:key] }
    global = statuses.first
    assert_equal true, global[:address_set]
    assert_equal false, global[:token_set]
    assert_equal false, global[:usable]
    local = statuses.last
    assert_equal true, local[:usable]
    assert_equal 'llama3.1', local[:model]
    assert_equal false, local[:token_set]
  end

  def test_verify_without_any_endpoint_returns_error
    result = WktimeAiBridge.verify
    assert_equal false, result[:ok]
    assert result[:error].present?
  end

  def test_verify_reports_the_reply_and_the_model
    stub_setting('wktime_ai_mcp_url' => 'https://ai.test/mcp', 'wktime_ai_mcp_token' => 'secret')
    stub_chat(WktimeAiMcpClient, :text => 'OK', :model => 'sensei-small')
    result = WktimeAiBridge.verify
    assert_equal true, result[:ok], result[:error].to_s
    assert_equal 'OK', result[:reply]
    assert_equal 'sensei-small', result[:model]
    assert_kind_of Integer, result[:latency_ms]
  end

  def test_verify_reports_a_failure_verbatim
    stub_setting('wktime_ai_mcp_url' => 'https://ai.test/mcp', 'wktime_ai_mcp_token' => 'secret')
    stub_chat_error(WktimeAiMcpClient, WktimeAiMcpClient::Error.new('boom'))
    result = WktimeAiBridge.verify
    assert_equal false, result[:ok]
    assert_includes result[:error], 'boom'
  end

  def test_ask_goes_to_the_local_endpoint_when_it_is_selected
    stub_setting('wktime_ai_url' => 'http://localhost:11434/v1', 'wktime_ai_model' => 'llama3.1')
    stub_chat(WktimeAiLocalClient, :text => 'local answer', :model => 'llama3.1')
    assert_equal 'local answer', WktimeAiBridge.ask('hello')
    assert_equal 'llama3.1', WktimeAiBridge.provider_model
  end

  def test_ask_swallows_a_transport_error
    stub_setting('wktime_ai_mcp_url' => 'https://ai.test/mcp', 'wktime_ai_mcp_token' => 'secret')
    stub_chat_error(WktimeAiMcpClient, WktimeAiMcpClient::Error.new('boom'))
    assert_nil WktimeAiBridge.ask('hello')
  end

  def test_mcp_status_reports_endpoint_count
    status = WktimeAiBridge.mcp_status
    assert_equal 'redmine_mcp', status[:key]
    assert_kind_of Integer, status[:tools]
  end

  def test_provider_names
    assert_equal I18n.t(:label_ai_global), WktimeAiBridge.provider_name(:global)
    assert_equal I18n.t(:label_ai_local), WktimeAiBridge.provider_name(:local)
    assert_nil WktimeAiBridge.provider_name('unknown')
  end

  private

  def stub_setting(values)
    original = @original
    merged = original.merge('wktime_ai_provider' => 'auto',
                            'wktime_ai_mcp_url' => '', 'wktime_ai_mcp_token' => '',
                            'wktime_ai_url' => '', 'wktime_ai_api_key' => '',
                            'wktime_ai_model' => '').merge(values)
    Setting.define_singleton_method(:plugin_redmine_wktime) { merged }
  end

  def restore_setting
    original = @original
    Setting.define_singleton_method(:plugin_redmine_wktime) { original }
  end

  def stub_chat(client, reply)
    keep(client)
    client.define_singleton_method(:chat) { |_prompt, **_opts| reply }
  end

  def stub_chat_error(client, error)
    keep(client)
    client.define_singleton_method(:chat) { |_prompt, **_opts| raise error }
  end

  def keep(client)
    @original_mcp_chat ||= WktimeAiMcpClient.method(:chat)
    @original_local_chat ||= WktimeAiLocalClient.method(:chat)
  end

  def restore_client(client, name, original)
    client.define_singleton_method(name, original) if original
  end
end
