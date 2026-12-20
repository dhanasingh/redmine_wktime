require File.expand_path('../../test_helper', __FILE__)

# ERPmine's own AI endpoint: one OpenAI-compatible /chat/completions contract,
# no provider branch, the key stored encrypted.
class WktimeAiLocalClientTest < ActiveSupport::TestCase
  Response = Struct.new(:code, :body)

  def setup
    @original = Setting.plugin_redmine_wktime.is_a?(Hash) ? Setting.plugin_redmine_wktime : {}
    stub_setting({})
  end

  def teardown
    original = @original
    Setting.define_singleton_method(:plugin_redmine_wktime) { original }
    WktimeAiLocalClient.define_singleton_method(:post_json, @original_post) if @original_post
  end

  def test_not_configured_without_address_and_model
    stub_setting('wktime_ai_url' => 'http://localhost:11434/v1')
    assert_not WktimeAiLocalClient.configured?
    stub_setting('wktime_ai_model' => 'llama3.1')
    assert_not WktimeAiLocalClient.configured?
    stub_setting('wktime_ai_url' => 'http://localhost:11434/v1', 'wktime_ai_model' => 'llama3.1')
    assert WktimeAiLocalClient.configured?
  end

  def test_a_local_server_needs_no_key
    stub_setting('wktime_ai_url' => 'http://localhost:11434/v1', 'wktime_ai_model' => 'llama3.1')
    assert_equal '', WktimeAiLocalClient.api_key
    assert WktimeAiLocalClient.configured?
  end

  def test_chat_without_configuration_raises
    error = assert_raises(WktimeAiLocalClient::Error) { WktimeAiLocalClient.chat('hi') }
    assert_includes error.message, 'not configured'
  end

  def test_chat_completions_path_is_appended_once
    stub_setting('wktime_ai_url' => 'https://ai.test/v1/')
    assert_equal 'https://ai.test/v1/chat/completions', WktimeAiLocalClient.endpoint_url
    stub_setting('wktime_ai_url' => 'https://ai.test/v1/chat/completions')
    assert_equal 'https://ai.test/v1/chat/completions', WktimeAiLocalClient.endpoint_url
  end

  def test_chat_sends_the_messages_and_the_model
    stub_setting('wktime_ai_url' => 'https://ai.test/v1', 'wktime_ai_model' => 'gpt-test')
    sent = nil
    body = JSON.generate('choices' => [{ 'message' => { 'content' => 'OK' } }], 'model' => 'gpt-test')
    stub_post do |_url, payload, _timeout|
      sent = payload
      Response.new('200', body)
    end
    reply = WktimeAiLocalClient.chat('hello', :system => 'be brief')
    assert_equal 'gpt-test', sent['model']
    assert_equal %w[system user], sent['messages'].map { |m| m['role'] }
    assert_equal 'be brief', sent['messages'].first['content']
    assert_equal 'hello', sent['messages'].last['content']
    assert_equal({ :text => 'OK', :model => 'gpt-test' }, reply)
  end

  def test_error_object_raises_with_the_service_message
    body = JSON.generate('error' => { 'message' => 'invalid api key' })
    error = assert_raises(WktimeAiLocalClient::Error) do
      WktimeAiLocalClient.parse_response(Response.new('401', body))
    end
    assert_includes error.message, 'invalid api key'
    assert_includes error.message, '401'
  end

  def test_empty_answer_raises
    body = JSON.generate('choices' => [{ 'message' => { 'content' => '' } }])
    error = assert_raises(WktimeAiLocalClient::Error) do
      WktimeAiLocalClient.parse_response(Response.new('200', body))
    end
    assert_includes error.message, 'no text'
  end

  def test_non_json_answer_raises
    error = assert_raises(WktimeAiLocalClient::Error) do
      WktimeAiLocalClient.parse_response(Response.new('200', '<html>proxy</html>'))
    end
    assert_includes error.message, 'did not answer JSON'
  end

  def test_endpoint_must_be_http_and_carry_no_credentials
    assert_raises(WktimeAiLocalClient::Error) { WktimeAiLocalClient.parse_endpoint('ftp://ai.test') }
    assert_raises(WktimeAiLocalClient::Error) { WktimeAiLocalClient.parse_endpoint('https://u:p@ai.test') }
    assert_raises(WktimeAiLocalClient::Error) { WktimeAiLocalClient.parse_endpoint('nope') }
    assert_equal 'localhost', WktimeAiLocalClient.parse_endpoint('http://localhost:11434/v1').host
  end

  def test_the_key_is_stored_encrypted_and_read_back_in_clear
    cipher = WktimeAiSecret.encrypt('sk-test-secret')
    assert_not_equal 'sk-test-secret', cipher
    assert_not_includes cipher, 'sk-test-secret'
    assert_equal 'sk-test-secret', WktimeAiSecret.decrypt(cipher)

    stub_setting('wktime_ai_api_key' => cipher)
    assert_equal 'sk-test-secret', WktimeAiLocalClient.api_key
  end

  def test_a_plain_stored_key_is_still_accepted
    stub_setting('wktime_ai_api_key' => 'sk-written-before-encryption')
    assert_equal 'sk-written-before-encryption', WktimeAiSecret.decrypt('sk-written-before-encryption')
  end

  private

  def stub_setting(values)
    original = @original
    merged = original.merge('wktime_ai_provider' => 'auto', 'wktime_ai_url' => '',
                            'wktime_ai_api_key' => '', 'wktime_ai_model' => '').merge(values)
    Setting.define_singleton_method(:plugin_redmine_wktime) { merged }
  end

  def stub_post(&block)
    @original_post ||= WktimeAiLocalClient.method(:post_json)
    WktimeAiLocalClient.define_singleton_method(:post_json, &block)
  end
end
