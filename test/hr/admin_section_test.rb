require_relative '../wktime_test_helper'

# The Administration section of the HR sidebar: a separate block for the setup
# pages, shown only to the users who hold the permission of those pages.
class AdminSectionTest < WktimePagesTestCase
  setup do
    ensure_builtin_groups
    ensure_issue_fixtures
    @admin = sign_in(create_test_user('admsec_admin', true))
    grant_erp_permission(@admin, 'A_EMP')
    grant_erp_permission(@admin, 'A_PAYRL')
  end

  test 'the sidebar carries the Administration section and its setup pages for an HR admin' do
    get '/wkdashboard/home'
    assert_response :success
    assert_includes response.body, 'id="rhr-nav-admin"'
    assert_includes response.body, 'Leave setup'
    assert_includes response.body, 'Payroll'
  end

  test 'a user without any HR permission sees no Administration section' do
    sign_in(create_test_user('admsec_plain', false))
    get '/wkdashboard/home'
    assert_response :success
    assert_not_includes response.body, 'id="rhr-nav-admin"'
    assert_not_includes response.body, 'Leave setup'
    assert_not_includes response.body, 'Checklist templates'
    assert_includes response.body, 'My leave'
  end

  test 'a plain user is refused the payroll, template and training administration pages' do
    sign_in(create_test_user('admsec_plain2', false))
    %w[/wkpayroll /wkonboarding/templates /wktraining/admin].each do |path|
      get path
      assert_response :forbidden, path
    end
  end

  test 'the payroll entry and page need the payroll permission, not just the HR one' do
    hr = create_test_user('admsec_hr', false)
    grant_erp_permission(hr, 'A_EMP')
    sign_in(hr)
    get '/wkdashboard/home'
    assert_response :success
    assert_includes response.body, 'id="rhr-nav-admin"'
    assert_includes response.body, 'Leave setup'
    assert_not_includes response.body, '>Payroll<'
    get '/wkpayroll'
    assert_response :forbidden
    get '/wkonboarding/templates'
    assert_response :success
    get '/wktraining/admin'
    assert_response :success
  end
end
