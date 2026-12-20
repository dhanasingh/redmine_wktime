require File.expand_path('../../test_helper', __FILE__)

# The <sensei-mcp> configuration document: parsed, validated, never trusted
# (a DOCTYPE is refused and the parse runs strict with no network).
class WktimeAiConfigXmlTest < ActiveSupport::TestCase
  SAMPLE = <<~XML
    <?xml version="1.0" encoding="UTF-8"?>
    <sensei-mcp version="1">
      <server>
        <enabled>1</enabled>
        <chat-enabled>1</chat-enabled>
        <endpoint>http://localhost:3300/sensei_mcp</endpoint>
        <protocol-version>2025-06-18</protocol-version>
        <tools>ai_chat</tools>
        <request-timeout>15</request-timeout>
        <instructions>Call ai_chat for a plain completion.</instructions>
      </server>
      <auth>
        <api-key>a1b2c3d4e5f6a1b2c3d4e5f6a1b2c3d4e5f6a1b2</api-key>
      </auth>
      <provider>
        <model>gpt-4o-mini</model>
      </provider>
    </sensei-mcp>
  XML

  def test_a_valid_document_is_parsed
    result = WktimeAiConfigXml.parse(SAMPLE)

    assert result[:ok], result[:errors].inspect
    config = result[:config]
    assert_equal 'http://localhost:3300/sensei_mcp', config[:endpoint]
    assert_equal true, config[:enabled]
    assert_equal true, config[:chat_enabled]
    assert_equal 15, config[:request_timeout]
    assert_equal %w[ai_chat], config[:tools]
    assert_equal 'gpt-4o-mini', config[:model]
    assert_equal '2025-06-18', config[:protocol_version]
    assert_equal 'api_key', config[:auth][:kind]
    assert_equal 'a1b2c3d4e5f6a1b2c3d4e5f6a1b2c3d4e5f6a1b2', config[:auth][:api_key]
  end

  # The document the Sensei plugin exports: the credential is <token>, and the
  # model settings sit under <provider>, request-timeout included.
  def test_the_sensei_export_document_is_accepted
    xml = <<~XML
      <?xml version="1.0" encoding="UTF-8"?>
      <sensei-mcp version="1">
        <server>
          <enabled>1</enabled>
          <chat-enabled>1</chat-enabled>
          <endpoint>http://localhost:3300/sensei_mcp</endpoint>
          <instructions>Call ai_chat for a plain completion.</instructions>
        </server>
        <auth>
          <token>a1b2c3d4e5f6a1b2c3d4e5f6a1b2c3d4e5f6a1b2</token>
        </auth>
        <provider>
          <model>gpt-4o-mini</model>
          <max-output-tokens>1024</max-output-tokens>
          <request-timeout>30</request-timeout>
        </provider>
      </sensei-mcp>
    XML
    result = WktimeAiConfigXml.parse(xml)

    assert result[:ok], result[:errors].inspect
    config = result[:config]
    assert_equal 'http://localhost:3300/sensei_mcp', config[:endpoint]
    assert_equal 'api_key', config[:auth][:kind]
    assert_equal 'a1b2c3d4e5f6a1b2c3d4e5f6a1b2c3d4e5f6a1b2', config[:auth][:api_key]
    assert_equal 'gpt-4o-mini', config[:model]
    assert_equal 30, config[:request_timeout]
    assert_equal 'Call ai_chat for a plain completion.', config[:instructions]
    assert_equal [], config[:tools]
  end

  def test_token_is_accepted_as_the_key
    result = WktimeAiConfigXml.parse(SAMPLE.sub('<api-key>', '<token>').sub('</api-key>', '</token>'))
    assert result[:ok], result[:errors].inspect
    assert_equal 'a1b2c3d4e5f6a1b2c3d4e5f6a1b2c3d4e5f6a1b2', result[:config][:auth][:api_key]
  end

  def test_the_server_timeout_wins_over_the_provider_one
    xml = SAMPLE.sub('<request-timeout>15</request-timeout>', '<request-timeout>11</request-timeout>')
                 .sub('</sensei-mcp>', '<provider><request-timeout>30</request-timeout></provider></sensei-mcp>')
    result = WktimeAiConfigXml.parse(xml)
    assert result[:ok], result[:errors].inspect
    assert_equal 11, result[:config][:request_timeout]
  end

  def test_an_empty_document_is_refused
    result = WktimeAiConfigXml.parse('   ')
    assert_equal false, result[:ok]
    assert_includes result[:errors].first, 'empty'
  end

  def test_a_doctype_is_refused
    xml = <<~XML
      <?xml version="1.0"?>
      <!DOCTYPE sensei-mcp [ <!ENTITY xxe SYSTEM "file:///etc/passwd"> ]>
      <sensei-mcp version="1"><server><endpoint>http://localhost:3300/sensei_mcp</endpoint></server></sensei-mcp>
    XML
    result = WktimeAiConfigXml.parse(xml)
    assert_equal false, result[:ok]
    assert_includes result[:errors].first, 'DOCTYPE'
  end

  def test_malformed_xml_is_refused
    result = WktimeAiConfigXml.parse('<sensei-mcp><server></sensei-mcp>')
    assert_equal false, result[:ok]
    assert_includes result[:errors].first, 'not valid XML'
  end

  def test_the_wrong_root_is_refused
    result = WktimeAiConfigXml.parse('<other><server><endpoint>http://x.test</endpoint></server></other>')
    assert_equal false, result[:ok]
    assert_includes result[:errors].first, 'sensei-mcp'
  end

  def test_an_unknown_version_is_reported
    result = WktimeAiConfigXml.parse(SAMPLE.sub('version="1"', 'version="2"'))
    assert_equal false, result[:ok]
    assert_includes result[:errors].first, 'version'
  end

  def test_a_missing_endpoint_is_refused
    result = WktimeAiConfigXml.parse(SAMPLE.sub('<endpoint>http://localhost:3300/sensei_mcp</endpoint>', ''))
    assert_equal false, result[:ok]
    assert_includes result[:errors].first, 'endpoint'
  end

  def test_an_endpoint_that_is_not_http_is_refused
    result = WktimeAiConfigXml.parse(SAMPLE.sub('http://localhost:3300/sensei_mcp', 'ftp://localhost/mcp'))
    assert_equal false, result[:ok]
    assert_includes result[:errors].first, 'http'
  end

  def test_an_endpoint_with_credentials_is_refused
    result = WktimeAiConfigXml.parse(SAMPLE.sub('http://localhost:3300/sensei_mcp', 'http://u:p@localhost/mcp'))
    assert_equal false, result[:ok]
    assert_includes result[:errors].first, 'credentials'
  end

  def test_no_auth_is_refused
    xml = SAMPLE.sub(%r{<auth>.*?</auth>}m, '').sub('<auth>', '')
    result = WktimeAiConfigXml.parse(xml)
    assert_equal false, result[:ok]
    assert_includes result[:errors].first, 'auth'
  end

  def test_an_incomplete_oauth_block_alone_is_refused
    xml = <<~XML
      <sensei-mcp version="1">
        <server><endpoint>http://localhost:3300/sensei_mcp</endpoint></server>
        <auth><oauth><client-id>solo</client-id></oauth></auth>
      </sensei-mcp>
    XML
    result = WktimeAiConfigXml.parse(xml)
    assert_equal false, result[:ok]
    assert_includes result[:errors].first, 'oauth'
  end

  def test_oauth_wins_over_an_api_key
    xml = <<~XML
      <sensei-mcp version="1">
        <server><endpoint>http://localhost:3300/sensei_mcp</endpoint></server>
        <auth>
          <api-key>a1b2c3d4e5f6a1b2c3d4e5f6a1b2c3d4e5f6a1b2</api-key>
          <oauth>
            <client-id>client-1</client-id>
            <client-secret>secret-1</client-secret>
            <token-url>http://localhost:3300/sensei_mcp/token</token-url>
            <grant-type>client_credentials</grant-type>
            <expires-in>3600</expires-in>
          </oauth>
        </auth>
      </sensei-mcp>
    XML
    result = WktimeAiConfigXml.parse(xml)
    assert result[:ok], result[:errors].inspect
    auth = result[:config][:auth]
    assert_equal 'oauth', auth[:kind]
    assert_equal 'client-1', auth[:client_id]
    assert_equal 'secret-1', auth[:client_secret]
    assert_equal 'http://localhost:3300/sensei_mcp/token', auth[:token_url]
    assert_equal 3600, auth[:expires_in]
  end

  def test_switches_off_are_warned_about
    xml = SAMPLE.sub('<enabled>1</enabled>', '<enabled>0</enabled>')
                 .sub('<chat-enabled>1</chat-enabled>', '<chat-enabled>0</chat-enabled>')
    result = WktimeAiConfigXml.parse(xml)
    assert result[:ok]
    assert_equal false, result[:config][:enabled]
    assert_equal false, result[:config][:chat_enabled]
    assert_equal 2, result[:warnings].size
  end

  def test_a_long_timeout_is_warned_about_and_clamped
    result = WktimeAiConfigXml.parse(SAMPLE.sub('<request-timeout>15</request-timeout>',
                                                 '<request-timeout>600</request-timeout>'))
    assert result[:ok]
    assert_equal 120, result[:config][:request_timeout]
    assert result[:warnings].any? { |w| w.include?('request-timeout') }
  end

  def test_a_missing_timeout_defaults
    result = WktimeAiConfigXml.parse(SAMPLE.sub('<request-timeout>15</request-timeout>', ''))
    assert result[:ok]
    assert_equal 15, result[:config][:request_timeout]
  end

  def test_tools_accept_comma_and_space_separated_lists
    result = WktimeAiConfigXml.parse(SAMPLE.sub('<tools>ai_chat</tools>', '<tools>ai_chat, list_things</tools>'))
    assert_equal %w[ai_chat list_things], result[:config][:tools]
    result = WktimeAiConfigXml.parse(SAMPLE.sub('<tools>ai_chat</tools>', '<tools>ai_chat list_things</tools>'))
    assert_equal %w[ai_chat list_things], result[:config][:tools]
  end
end
