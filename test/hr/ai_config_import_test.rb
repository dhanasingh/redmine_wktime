require_relative '../wktime_test_helper'

# The "Import MCP configuration" card: a pasted <sensei-mcp> document is
# previewed, then applied — secrets encrypted, provider set to Global.
class AiConfigImportTest < WktimePagesTestCase
  DOCUMENT = <<~XML.freeze
    <?xml version="1.0" encoding="UTF-8"?>
    <sensei-mcp version="1">
      <server>
        <enabled>1</enabled>
        <chat-enabled>1</chat-enabled>
        <endpoint>http://localhost:3300/sensei_mcp</endpoint>
        <tools>ai_chat</tools>
        <request-timeout>15</request-timeout>
      </server>
      <auth>
        <api-key>a1b2c3d4e5f6a1b2c3d4e5f6a1b2c3d4e5f6a1b2</api-key>
      </auth>
    </sensei-mcp>
  XML

  def setup
    @previous = Setting.plugin_redmine_wktime
    ensure_builtin_groups
    @admin = sign_in(create_test_user('ai_import_admin', true))
  end

  def teardown
    Setting.plugin_redmine_wktime = @previous || {}
  end

  def post_config(xml, apply: false)
    params = { :xml => xml }
    params[:apply] = '1' if apply
    post '/wkaitest/ai_config', :params => params
    assert_response :success
    JSON.parse(response.body)
  end

  test 'preview shows the parsed values with the key masked and writes nothing' do
    answer = post_config(DOCUMENT)

    assert answer['ok'], answer['errors'].inspect
    preview = answer['preview']
    assert_equal 'http://localhost:3300/sensei_mcp', preview['endpoint']
    assert_equal 'api_key', preview['auth_kind']
    assert_equal '•••••••• (40 characters)', preview['api_key_masked']
    assert_equal 15, preview['request_timeout']
    assert_equal %w[ai_chat], preview['tools']
    assert_nil answer['applied']
    assert WktimeAiMcpClient.url.blank?
    assert_not_includes response.body, 'a1b2c3d4e5f6a1b2c3d4e5f6a1b2c3d4e5f6a1b2'
  end

  test 'apply stores the endpoint, the timeout and the key encrypted' do
    answer = post_config(DOCUMENT, apply: true)

    assert answer['ok'], answer['errors'].inspect
    assert_equal true, answer['applied']
    assert_equal 'http://localhost:3300/sensei_mcp', WktimeAiMcpClient.url
    assert_equal 15, WktimeAiMcpClient.read_timeout
    assert_equal 'global', Setting.plugin_redmine_wktime['wktime_ai_provider']

    stored = Setting.plugin_redmine_wktime['wktime_ai_mcp_token'].to_s
    assert_not_includes stored, 'a1b2c3d4e5f6a1b2c3d4e5f6a1b2c3d4e5f6a1b2'
    assert_equal 'a1b2c3d4e5f6a1b2c3d4e5f6a1b2c3d4e5f6a1b2', WktimeAiMcpClient.token
    assert_equal :global, WktimeAiBridge.provider
  end

  test 'apply with an oauth block stores the client and clears the api key' do
    xml = DOCUMENT.sub(%r{<auth>.*</auth>}m, <<~AUTH)
      <auth>
        <api-key>a1b2c3d4e5f6a1b2c3d4e5f6a1b2c3d4e5f6a1b2</api-key>
        <oauth>
          <client-id>client-1</client-id>
          <client-secret>secret-1</client-secret>
          <token-url>http://localhost:3300/sensei_mcp/token</token-url>
        </oauth>
      </auth>
    AUTH

    answer = post_config(xml, apply: true)

    assert answer['ok'], answer['errors'].inspect
    assert_equal 'oauth', answer['preview']['auth_kind']
    assert_equal 'client-1', WktimeAiMcpClient.client_id
    assert_equal 'secret-1', WktimeAiMcpClient.client_secret
    assert_equal 'http://localhost:3300/sensei_mcp/token', WktimeAiMcpClient.token_url
    assert WktimeAiMcpClient.oauth?
    assert_equal '', Setting.plugin_redmine_wktime['wktime_ai_mcp_token'].to_s
    assert_not_includes Setting.plugin_redmine_wktime['wktime_ai_mcp_client_secret'].to_s, 'secret-1'
  end

  test 'a document with a doctype is refused and nothing is saved' do
    xml = "<?xml version=\"1.0\"?>\n<!DOCTYPE sensei-mcp [ <!ENTITY x SYSTEM \"file:///etc/passwd\"> ]>\n" \
          '<sensei-mcp version="1"><server><endpoint>http://localhost:3300/sensei_mcp</endpoint></server>' \
          '<auth><api-key>k</api-key></auth></sensei-mcp>'

    post '/wkaitest/ai_config', :params => { :xml => xml, :apply => '1' }

    assert_response :unprocessable_entity
    answer = JSON.parse(response.body)
    assert_equal false, answer['ok']
    assert_includes answer['errors'].first, 'DOCTYPE'
    assert WktimeAiMcpClient.url.blank?
  end

  test 'a non-admin cannot apply' do
    user = create_test_user('ai_import_user', false)
    grant_erp_permission(user, 'A_EMP')
    sign_in(user)

    answer = post_config(DOCUMENT, apply: true)

    assert answer['ok']
    assert_nil answer['applied']
    assert WktimeAiMcpClient.url.blank?
  end

  test 'the settings page carries the import card' do
    get '/settings/plugin/redmine_wktime'

    assert_response :success
    assert_includes response.body, 'wk-ai-import-xml'
    assert_includes response.body, 'wk-ai-import-preview'
    assert_includes response.body, 'wk-ai-import-apply'
  end
end
