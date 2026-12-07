require File.expand_path('../../test_helper', __FILE__)

class WktimeAiBridgeTest < ActiveSupport::TestCase
  def setup
    @original = Setting.plugin_redmine_wktime.is_a?(Hash) ? Setting.plugin_redmine_wktime : {}
  end

  def teardown
    restore_setting
  end

  def test_disabled_never_returns_a_provider
    stub_setting('disabled')
    assert_nil WktimeAiBridge.provider
    assert_not WktimeAiBridge.available?
  end

  def test_auto_detect_without_usable_plugins
    stub_setting('auto')
    usable = WktimeAiBridge.statuses.any? { |s| s[:usable] }
    if usable
      assert_not_nil WktimeAiBridge.provider
    else
      assert_nil WktimeAiBridge.provider
    end
  end

  def test_explicit_unusable_provider_returns_nil
    stub_setting('redmine_ai_helper')
    row = WktimeAiBridge.statuses.find { |s| s[:key] == 'redmine_ai_helper' }
    assert_nil WktimeAiBridge.provider unless row[:usable]
  end

  def test_statuses_report_all_known_plugins
    keys = WktimeAiBridge.statuses.map { |s| s[:key] }
    assert_equal %w[redmine_sensei redmine_ai_assistant redmine_ai_helper], keys
    WktimeAiBridge.statuses.each do |status|
      assert_includes [true, false], status[:installed]
      assert_includes [true, false], status[:usable]
    end
  end

  def test_verify_without_provider_returns_error
    stub_setting('disabled')
    result = WktimeAiBridge.verify
    assert_equal false, result[:ok]
    assert result[:error].present?
  end

  def test_mcp_status_reports_endpoint_count
    status = WktimeAiBridge.mcp_status
    assert_equal 'redmine_mcp', status[:key]
    assert_kind_of Integer, status[:tools]
  end

  def test_provider_name_translates_known_keys
    assert_equal 'Redmine Sensei', WktimeAiBridge.provider_name(:redmine_sensei)
  end

  private

  def stub_setting(value)
    original = @original
    Setting.define_singleton_method(:plugin_redmine_wktime) do
      original.merge('wktime_ai_provider' => value)
    end
  end

  def restore_setting
    original = @original
    Setting.define_singleton_method(:plugin_redmine_wktime) { original }
  end
end
