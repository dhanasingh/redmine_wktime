require_relative '../wktime_test_helper'

class RoleDashboardsTest < WktimePagesTestCase
  setup do
    ensure_builtin_groups
    @admin = sign_in(create_test_user('dash_admin', true))
    grant_erp_permission(@admin, 'A_EMP')
  end

  test 'the executive dashboard renders the workforce KPIs' do
    get '/wkdashboard/executive'
    assert_response :success
    assert_includes response.body, 'Executive'
    %w[Total\ workforce Employee\ turnover Retention\ rate Payroll\ cost Headcount\ trend Workforce\ by\ department Salary\ trend Recruitment].each do |label|
      assert_includes response.body, label
    end
  end

  test 'the finance dashboard renders the payroll KPIs and runs by status' do
    get '/wkdashboard/finance'
    assert_response :success
    assert_includes response.body, 'Finance and payroll'
    %w[Total\ payroll\ cost Gross\ salary Net\ salary Employee\ deductions Employer\ contributions Reimbursements\ to\ pay].each do |label|
      assert_includes response.body, label
    end
    assert_includes response.body, 'Payroll runs by status'
    assert_includes response.body, 'Payroll runs waiting for my approval'
  end

  test 'the HR admin and operations dashboards render the queue counts' do
    get '/wkdashboard/hr_admin'
    assert_response :success
    assert_includes response.body, 'Pending approvals'
    assert_includes response.body, 'Leave requests'
    assert_includes response.body, 'Onboarding and offboarding'
    get '/wkdashboard/hr_operations'
    assert_response :success
    assert_includes response.body, 'Pending HR tasks'
    assert_includes response.body, 'Onboarding in progress'
    assert_includes response.body, 'Upcoming holidays'
  end

  test 'my team dashboard lists direct reports' do
    member = create_test_user('dash_member', false)
    member.parent_id = @admin.id
    member.save(:validate => false)
    get '/wkdashboard/manager'
    assert_response :success
    assert_includes response.body, 'My team'
    assert_includes response.body, member.name
  end

  test 'my dashboard renders for a user without any HR permission' do
    user = sign_in(create_test_user('dash_plain', false))
    user.instance_variable_set(:@wktime_erp_permissions, nil)
    get '/wkdashboard/my_dashboard'
    assert_response :success
    assert_includes response.body, 'My dashboard'
    assert_includes response.body, 'My payslips'
  end

  test 'a plain user cannot open the executive dashboard' do
    user = sign_in(create_test_user('dash_nobody', false))
    user.instance_variable_set(:@wktime_erp_permissions, nil)
    get '/wkdashboard/executive'
    assert_response :forbidden
  end

  test 'headcount and turnover come from the employee records' do
    employee = create_test_user('dash_emp', false)
    wk = WkUser.find_by(:user_id => employee.id)
    wk.join_date = Date.current - 2.years
    wk.save(:validate => false)
    metrics = WkDashboardMetrics.new(:from => Date.current - 1.year, :to => Date.current)
    before = metrics.headcount
    wk.termination_date = Date.current - 1.month
    wk.save(:validate => false)
    after = WkDashboardMetrics.new(:from => Date.current - 1.year, :to => Date.current)
    assert_operator after.headcount, :<=, before
    assert_operator after.exits, :>=, 1
    assert_operator after.turnover_percent, :>, 0
  end

  test 'the period quick-select and the dash card markup are rendered' do
    get '/wkdashboard/executive', :params => { :period => 'month' }
    assert_response :success
    assert_includes response.body, 'rhr-dash-grid'
    assert_includes response.body, 'rhr-dash-card-head'
    assert_includes response.body, 'rhr-dash-kpi-value'
    assert_includes response.body, 'rhr-dc-figure'
    assert_includes response.body, 'rhr-dc-grid'
    assert_includes response.body, 'rhr-dc-axis'
    assert_includes response.body, 'rhr-dc-details'
    assert_includes response.body, 'Show data'
    assert_includes response.body, 'id="dash_period"'
    assert_includes response.body, 'Last 12 months'
    assert_includes response.body, "value=\"#{Date.current.beginning_of_month}\""
  end

  test 'the dashboard exports its measures as CSV' do
    get '/wkdashboard/executive.csv'
    assert_response :success
    assert_includes response.body.lines.first, 'measure,value'
    assert_includes response.body, 'Total workforce'
    assert_includes response.body, 'Employee turnover %'
  end

  test 'the date range filter is applied' do
    get '/wkdashboard/executive', :params => { :from => '2026-01-01', :to => '2026-03-31' }
    assert_response :success
    assert_includes response.body, 'value="2026-01-01"'
    assert_includes response.body, 'value="2026-03-31"'
  end

  test 'the HR admin dashboard offers position, employment type and legal entity filters' do
    create_enum('PS', 'Accountant')
    create_enum('LE', 'Demo GmbH')
    get '/wkdashboard/hr_admin'
    assert_response :success
    %w[dash_position dash_employment_type dash_legal_entity].each do |id|
      assert_includes response.body, "id=\"#{id}\""
    end
    assert_includes response.body, 'Accountant'
    assert_includes response.body, 'Demo GmbH'
    get '/wkdashboard/hr_operations'
    assert_response :success
    assert_includes response.body, 'id="dash_ops_type"'
    get '/wkdashboard/executive'
    assert_response :success
    assert_includes response.body, 'id="dash_currency"'
  end

  test 'the position, employment type and legal entity filters narrow the workforce' do
    position = create_enum('PS', 'Accountant')
    entity = create_enum('LE', 'Demo GmbH')
    included = create_test_user('dash_filter_in', false)
    excluded = create_test_user('dash_filter_out', false)
    [included, excluded].each do |u|
      wk = WkUser.find_by(:user_id => u.id)
      wk.join_date = Date.current - 30
      wk.save(:validate => false)
    end
    wk = WkUser.find_by(:user_id => included.id)
    wk.position_id = position.id
    wk.employment_type = 'full_time'
    wk.legal_entity_id = entity.id
    wk.save(:validate => false)
    other = WkUser.find_by(:user_id => excluded.id)
    other.position_id = create_enum('PS', 'Account Executive').id
    other.employment_type = 'contract'
    other.save(:validate => false)

    metrics = WkDashboardMetrics.new(:from => Date.current - 30, :to => Date.current,
                                     :position_id => position.id)
    assert_equal 1, metrics.headcount
    metrics = WkDashboardMetrics.new(:from => Date.current - 30, :to => Date.current,
                                     :employment_type => 'full_time')
    assert_equal 1, metrics.headcount
    metrics = WkDashboardMetrics.new(:from => Date.current - 30, :to => Date.current,
                                     :legal_entity_id => entity.id)
    assert_equal 1, metrics.headcount
    baseline = WkDashboardMetrics.new(:from => Date.current - 30, :to => Date.current).headcount
    assert_equal 1, WkDashboardMetrics.new(:from => Date.current - 30, :to => Date.current,
                                           :position_id => position.id).headcount
    assert_operator baseline, :>, 1
  end

  test 'legal entities are managed on the org master data screen' do
    get '/wkorg/legal_entities'
    assert_response :success
    assert_includes response.body, 'Legal entities'
    post '/wkorg/legal_entities', :params => { :entry => { :name => 'Demo GmbH', :active => '1' } }
    assert_response :redirect
    assert_equal 'Demo GmbH', WkCrmEnumeration.find_by(:enum_type => 'LE', :name => 'Demo GmbH').name
  end
end
