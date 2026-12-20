require_relative '../wktime_test_helper'

class HrDashboardsPagesTest < WktimePagesTestCase
  setup do
    ensure_builtin_groups
    @admin = sign_in(create_test_user('hr_hub_admin', true))
    grant_erp_permission(@admin, 'A_EMP')
  end

  test 'the performance dashboard tab renders the performance metrics' do
    get '/wkdashboard/hr_hub', :params => { :hub_tab => 'performance' }
    assert_response :success
    assert_includes response.body, 'Performance'
    assert_includes response.body, 'Active cycles'
    assert_includes response.body, 'Overdue reviews'
    assert_includes response.body, '/wkperformance/cycles'
  end

  test 'the recruitment dashboard tab renders the recruitment metrics' do
    get '/wkdashboard/hr_hub', :params => { :hub_tab => 'recruitment' }
    assert_response :success
    assert_includes response.body, 'Recruitment'
    assert_includes response.body, 'Open requisitions'
    assert_includes response.body, 'Active applications'
    assert_includes response.body, '/wkrecruitment/requisitions'
  end

  test 'the hub lists the performance and recruitment tabs' do
    get '/wkdashboard/hr_hub'
    assert_response :success
    assert_includes response.body, 'hub_tab=performance'
    assert_includes response.body, 'hub_tab=recruitment'
  end
end
