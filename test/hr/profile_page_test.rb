require_relative '../wktime_test_helper'

# The employee profile page (wkuser#show / wkuser#profile) in the scrap's markup:
# rhr-dl facts lists, a reporting-line list, the export card and the record
# actions, in both navigation layouts.
class ProfilePageTest < WktimePagesTestCase
  setup do
    ensure_builtin_groups
    ensure_issue_fixtures
    @admin = sign_in(create_test_user('profile_page_admin', true))
    %w[A_EMP A_ATTEND M_BILL].each { |p| grant_erp_permission(@admin, p) }
  end

  def with_plugin_settings(values)
    previous = Setting.plugin_redmine_wktime
    Setting.plugin_redmine_wktime = (previous || {}).merge(values)
    yield
  ensure
    Setting.plugin_redmine_wktime = previous || {}
  end

  %w[left top].each do |layout|
    test "the profile page uses the scrap markup in the #{layout} layout" do
      with_plugin_settings('wktime_navigation_layout' => layout) do
        get '/wkuser/profile'
        assert_response :success
        body = response.body
        assert_equal 7, body.scan('class="rhr-card"').size, 'cards'
        assert_equal 3, body.scan('class="rhr-dl"').size, 'facts lists'
        assert_includes body, 'class="rhr-breadcrumbs"'
        assert_includes body, 'rhr-profile-head'
        assert_includes body, 'class="rhr-btn rhr-btn--danger"', 'record termination button'
        %w[rhr-sec-work rhr-sec-employment rhr-sec-personal rhr-sec-line rhr-sec-data rhr-sec-admin].each do |id|
          assert_includes body, id, "missing section #{id}"
        end
        assert_not_includes body, 'class="wk-kv"'
        assert_not_includes body, 'rhr-sec-redmine'
        assert_not_includes body, 'rhr-sec-reports'
        assert_not_includes body, 'onb-assets'
      end
    end
  end

  test 'the reporting line lists the management chain and the direct reports' do
    top = create_test_user('profile_page_ceo')
    middle = create_test_user('profile_page_mid')
    employee = create_test_user('profile_page_emp')
    middle.update!(:parent_id => top.id)
    employee.update!(:parent_id => middle.id)

    get "/wkuser/#{employee.id}"
    assert_response :success
    body = response.body
    assert_includes body, 'class="rhr-list"'
    assert_includes body, 'class="rhr-person"'
    assert_includes body, 'rhr-avatar--sm'
    assert_includes body, middle.name
    assert_includes body, top.name

    get "/wkuser/#{middle.id}"
    assert_response :success
    assert_includes response.body, employee.name
  end

  test 'a missing value renders the not-set marker' do
    get '/wkuser/profile'
    assert_response :success
    assert_includes response.body, 'class="rhr-muted" aria-label="Not set"'
  end
end
