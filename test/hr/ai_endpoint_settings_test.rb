require_relative '../wktime_test_helper'

# Settings -> AI Integration: a global AI (MCP endpoint) and a local AI
# (ERPmine's OpenAI-compatible endpoint), neither of which names an AI plugin.
class AiEndpointSettingsTest < WktimePagesTestCase
  def setup
    @previous = Setting.plugin_redmine_wktime
    ensure_builtin_groups
    sign_in(create_test_user('ai_endpoint_admin', true))
    # The Agile plugin ticks its scheduler on a page load; the test database
    # does not carry that plugin's columns, and the background job's SQL error
    # would abort this transactional test. Keep the tick out of it.
    if defined?(ScrumSchedulerLease)
      @original_due = ScrumSchedulerLease.method(:due?)
      ScrumSchedulerLease.define_singleton_method(:due?) { false }
    end
  end

  def teardown
    Setting.plugin_redmine_wktime = @previous || {}
    ScrumSchedulerLease.define_singleton_method(:due?, @original_due) if @original_due
  end

  def save(values)
    post '/settings/plugin/redmine_wktime', :params => { :settings => values }
    assert_response :redirect
  end

  test 'the settings page asks for both endpoints' do
    get '/settings/plugin/redmine_wktime'

    assert_response :success
    assert_includes response.body, 'settings[wktime_ai_mcp_url]'
    assert_includes response.body, 'settings[wktime_ai_mcp_token]'
    assert_includes response.body, 'settings[wktime_ai_url]'
    assert_includes response.body, 'settings[wktime_ai_api_key]'
    assert_includes response.body, 'settings[wktime_ai_model]'
  end

  test 'the provider choice is auto, global, local or disabled' do
    get '/settings/plugin/redmine_wktime'

    assert_response :success
    select = response.body[/<select[^>]*id="settings_wktime_ai_provider".*?<\/select>/m].to_s
    %w[auto global local disabled].each { |value| assert_includes select, "value=\"#{value}\"" }
    assert_not_includes select, 'redmine_sensei'
    assert_not_includes select, 'redmine_ai_assistant'
  end

  test 'the global endpoint is saved' do
    save('wktime_ai_mcp_url' => 'https://ai.example/mcp', 'wktime_ai_mcp_token' => 'endpoint-secret')

    assert_equal 'https://ai.example/mcp', WktimeAiMcpClient.url
    assert_equal 'endpoint-secret', WktimeAiMcpClient.token
    assert_equal :global, WktimeAiBridge.provider
  end

  test 'the local endpoint is saved and its key is stored encrypted' do
    save('wktime_ai_provider' => 'local', 'wktime_ai_url' => 'http://localhost:11434/v1',
         'wktime_ai_model' => 'llama3.1', 'wktime_ai_api_key' => 'sk-local-secret')

    stored = Setting.plugin_redmine_wktime['wktime_ai_api_key'].to_s
    assert_not_equal 'sk-local-secret', stored
    assert_not_includes stored, 'sk-local-secret'
    assert_equal 'sk-local-secret', WktimeAiLocalClient.api_key
    assert_equal 'llama3.1', WktimeAiLocalClient.model
    assert_equal :local, WktimeAiBridge.provider
  end

  test 'a blank key field keeps the stored key' do
    save('wktime_ai_url' => 'http://localhost:11434/v1', 'wktime_ai_model' => 'llama3.1',
         'wktime_ai_api_key' => 'sk-local-secret')
    save('wktime_ai_url' => 'http://localhost:11434/v1', 'wktime_ai_model' => 'llama3.2',
         'wktime_ai_api_key' => '')

    assert_equal 'sk-local-secret', WktimeAiLocalClient.api_key
    assert_equal 'llama3.2', WktimeAiLocalClient.model
  end

  test 'the page never echoes the stored key back' do
    save('wktime_ai_url' => 'http://localhost:11434/v1', 'wktime_ai_model' => 'llama3.1',
         'wktime_ai_api_key' => 'sk-local-secret')

    get '/settings/plugin/redmine_wktime'

    assert_response :success
    assert_not_includes response.body, 'sk-local-secret'
    assert_includes response.body, 'settings[wk_ai_api_key_clear]'
  end

  test 'the stored key can be removed' do
    save('wktime_ai_url' => 'http://localhost:11434/v1', 'wktime_ai_model' => 'llama3.1',
         'wktime_ai_api_key' => 'sk-local-secret')
    save('wktime_ai_url' => 'http://localhost:11434/v1', 'wktime_ai_model' => 'llama3.1',
         'wktime_ai_api_key' => '', 'wk_ai_api_key_clear' => '1')

    assert_equal '', WktimeAiLocalClient.api_key
    assert_nil Setting.plugin_redmine_wktime['wk_ai_api_key_clear']
  end
end
