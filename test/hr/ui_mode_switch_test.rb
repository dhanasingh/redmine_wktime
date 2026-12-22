require_relative '../wktime_test_helper'

# The Modern / Legacy switch: every HR screen that has an ERPmine classic
# screen shows the switch, the choice is stored per user in the database and
# the legacy choice lands on the ERPmine screen of the same feature.
class UiModeSwitchTest < WktimePagesTestCase
  setup do
    ensure_builtin_groups
    ensure_issue_fixtures
    @admin = sign_in(create_test_user('uimode_switch', true))
    %w[A_EMP A_ATTEND M_BILL A_PAYRL A_TRAIN M_PERF A_RECRUIT].each { |p| grant_erp_permission(@admin, p) }
  end

  test 'screens with an ERPmine counterpart show the switch on both sides' do
    WktimeHrLegacy::PAIRS.each do |modern, legacy|
      get modern
      assert_response :success, modern
      assert_select '.rwk-ui-switch', 1, "no switch on #{modern}"
      targets = css_select("input[name='back_url']").map { |i| i['value'].to_s }
      assert targets.any? { |v| v.start_with?(legacy.split('?').first) },
             "no legacy link on #{modern}: #{targets.inspect}"

      legacy_url = WktimeHrLegacy.legacy_url_for(modern, @admin)
      get legacy_url
      assert_response :success, legacy_url
      assert_select '.rwk-ui-switch', 1, "no switch on #{legacy_url}"
    end
  end

  test 'screens without an ERPmine counterpart do not show the switch' do
    ['/wkholidayadmin', '/wkcompensation'].each do |path|
      get path
      assert_response :success, path
      assert_select '.rwk-ui-switch', 0, "unexpected switch on #{path}"
    end
  end

  test 'the choice is stored in the database and defaults to modern' do
    get '/wkleaveadmin'
    assert_response :success
    assert_nil User.find(@admin.id).preference[:wk_ui_mode]

    post '/wkbase/ui_mode', params: { mode: 'legacy', back_url: '/wkattendance/leavesettings' }
    assert_response :redirect
    assert_equal '/wkattendance/leavesettings', URI(response.location).path
    assert_equal 'legacy', User.find(@admin.id).preference[:wk_ui_mode]

    post '/wkbase/ui_mode', params: { mode: 'modern', back_url: '/wkleaveadmin' }
    assert_equal 'modern', User.find(@admin.id).preference[:wk_ui_mode]
  end

  test 'the legacy choice renders the ERPmine screen of the feature' do
    post '/wkbase/ui_mode', params: { mode: 'legacy', back_url: '/wkmyattendance' }

    get '/wkmyattendance'
    assert_response :redirect
    assert_equal '/wktime', URI(response.location).path

    get '/wkleaveadmin'
    assert_equal '/wkattendance/leavesettings', URI(response.location).path

    get '/wkholidayadmin'
    assert_response :success

    post '/wkbase/ui_mode', params: { mode: 'modern', back_url: '/wkmyattendance' }
    get '/wkmyattendance'
    assert_response :success
  end
end
