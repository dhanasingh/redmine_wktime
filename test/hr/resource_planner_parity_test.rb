require_relative '../wktime_test_helper'

# The Resource Planner instance of the scrap (resources.redminekit.com) served a
# second Redmine: the planner screens, the leave screens behind it and the
# separate request page. These are the gaps that cross-check turned up.
class ResourcePlannerParityTest < WktimePagesTestCase
  setup do
    ensure_builtin_groups
    ensure_issue_fixtures
    @admin = sign_in(create_test_user('rp_parity_admin', true))
    %w[A_EMP A_ATTEND V_REPORT A_PAYRL ADM_ERP A_PLANNER].each { |p| grant_erp_permission(@admin, p) }
    Setting.plugin_redmine_wktime = (Setting.plugin_redmine_wktime || {}).merge(
      'wktime_enable_time_module' => '1', 'wktime_enable_expense_module' => '1')
  end

  test 'the planner pages carry the scrap section nav and an h1 title' do
    { '/wkplanner' => 'Resource Planner', '/wkplanner/capacity' => 'Capacity Planning',
      '/wkplanner/forecast' => 'Forecast', '/wkplanner/balancing' => 'Balancing',
      '/wkplanner/dashboard' => 'Dashboard' }.each do |path, title|
      get path
      assert_response :success, "#{path} answered #{response.status}"
      assert_includes response.body, 'wk-planner-section-nav'
      assert_includes response.body, 'href="/wkleaverequest/my_leave"'
      headings = response.body.scan(%r{<h1[^>]*>(.*?)</h1>}m).flatten.map { |h| h.gsub(/<[^>]+>/, '').gsub(/\s+/, ' ').strip }
      assert_equal title, headings.reject { |h| h == 'Redmine' }.first, "#{path} heading"
    end
  end

  test 'capacity, forecast and balancing carry the capacity tab strip' do
    %w[/wkplanner/capacity /wkplanner/forecast /wkplanner/balancing].each do |path|
      get path
      assert_response :success
      assert_includes response.body, 'wk-planner-cap-tabs'
      assert_includes response.body, 'wk-planner-cap-tab'
    end
  end

  test 'the planner index offers New Booking and the start and due date filters' do
    get '/wkplanner'
    assert_response :success
    assert_includes response.body, 'New Booking'
    assert_includes response.body, 'id="start"'
    assert_includes response.body, 'id="due"'
  end

  test 'the capacity legend uses the scrap band wording and the table is headed User' do
    get '/wkplanner/capacity'
    assert_response :success
    assert_includes response.body, 'Available &lt;50%'
    assert_includes response.body, 'Overbooked &gt;100%'
    assert_includes response.body, '>User<'
  end

  test 'the balancing table head is rendered even with no suggestions' do
    get '/wkplanner/balancing'
    assert_response :success
    assert_includes response.body, 'Suggestion'
    assert_includes response.body, '<thead>'
  end

  test 'the scrap resource_planner URLs answer' do
    { '/resource_planner' => 'Resource Planner', '/resource_planner/capacity' => 'Capacity Planning',
      '/resource_planner/forecast' => 'Forecast', '/resource_planner/balancing' => 'Balancing',
      '/resource_planner/dashboards' => 'Dashboard', '/wkplanner/dashboards' => 'Dashboard' }.each do |path, title|
      get path
      assert_response :success, "#{path} answered #{response.status}"
      assert_includes response.body, 'wk-planner-section-nav'
      assert_includes response.body, title
    end
    get '/resource_planner/leave/new'
    assert_response :success
    assert_includes response.body, 'Leave type'
    get '/resource_planner/leave/approvals'
    assert_response :success
    get '/resource_planner/leave'
    assert_response :success
  end

  test 'the leave request new page answers and an unknown leave id is 404' do
    get '/wkleaverequest/new'
    assert_response :success
    assert_includes response.body, 'Leave type'
    %w[/wkleaverequest/99999999 /wkleaverequest/abc /wkleaverequest/0].each do |path|
      get path
      assert_response :not_found, "#{path} answered #{response.status}"
    end
  end

  test 'the leave approvals list carries the scrap columns, the clash note and the decision' do
    employee = create_test_user('rp_parity_emp', false)
    leave_type = Issue.new(:subject => 'Annual leave', :project_id => Project.first.id, :tracker_id => Tracker.first.id,
                           :status_id => IssueStatus.first.id, :priority_id => IssuePriority.first.id,
                           :author_id => @admin.id)
    save_ignoring_fts(leave_type)
    request = WkLeaveReq.new(:user_id => employee.id, :leave_type_id => leave_type.id,
                             :start_date => Date.current + 3, :end_date => Date.current + 4,
                             :leave_reasons => 'Family event', :status => 'S')
    request.save(:validate => false)
    WkStatus.create!(:status_for_id => request.id, :status_for_type => 'WkLeaveReq', :status => 'S',
                     :status_date => Time.current)
    get '/wkleaverequest/approvals'
    assert_response :success
    assert_includes response.body, 'Waiting for my approval'
    assert_includes response.body, 'Annual leave'
    assert_includes response.body, 'Leave Request'
    assert_includes response.body, 'rhr-card-head'
    assert_includes response.body, 'value="approve"'
    assert_includes response.body, 'Approve'
    assert_includes response.body, 'Reject'
  end

  test 'no page renders a generator stub heading' do
    %w[/wkplanner /wkplanner/capacity /wkuser/directory /wkleaverequest/approvals].each do |path|
      get path
      assert_response :success
      assert_not_includes response.body, 'Controller#index'
    end
  end
end
