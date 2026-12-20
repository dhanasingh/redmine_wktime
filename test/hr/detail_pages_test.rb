require_relative '../wktime_test_helper'

# Step 6 of the gap plan: the detail pages the scrap has for rows that we only
# listed before.
class HrDetailPagesTest < WktimePagesTestCase
  setup do
    ensure_builtin_groups
    @admin = sign_in(create_test_user('detail_admin', true))
    ensure_issue_fixtures
  end

  test 'the holiday group and calendar detail pages render' do
    group = WkHolidayGroup.create!(:name => 'Germany', :code => 'DE')
    get "/wkholidayadmin/groups/#{group.id}"
    assert_response :success
    assert_includes response.body, 'Germany'
    calendar = WkHolidayCalendar.create!(:name => 'Germany – Berlin', :year => 2027)
    WkPublicHoliday.create!(:holiday_date => Date.new(2027, 5, 1), :description => 'Labour day')
    get "/wkpublicholiday/calendars/#{calendar.id}"
    assert_response :success
    assert_includes response.body, 'Germany – Berlin'
    assert_includes response.body, 'Labour day'
  end

  test 'the document, training course, improvement plan and payslip template detail pages render' do
    employee = create_test_user('detail_emp', false)
    document = WkHrDocument.create!(:user_id => employee.id, :title => 'Signed contract')
    get "/wkhrdocument/#{document.id}"
    assert_response :success
    assert_includes response.body, 'Signed contract'

    course = WkTraining.create!(:name => 'Safety basics', :category => 'Safety')
    get "/wktraining/catalog/#{course.id}"
    assert_response :success
    assert_includes response.body, 'Safety basics'

    plan = WkPerformancePlan.create!(:employee_id => employee.id, :title => 'Improve delivery', :status => 'active')
    get "/wkperformance/plans/#{plan.id}"
    assert_response :success
    assert_includes response.body, 'Improve delivery'

    template = WkPayslipTemplate.create!(:name => 'Standard payslip')
    get "/wkpayrolladmin/payslip_templates/#{template.id}"
    assert_response :success
    assert_includes response.body, 'Standard payslip'
  end

  test 'the project, workforce reports, candidate and application pages render' do
    project = ensure_issue_fixtures
    WkWorkforceAllocation.create!(:project_id => project.id, :employee_id => @admin.id,
                                  :allocation_mode => 'percent', :allocation_percent => 50,
                                  :start_on => Date.current, :status => 'planned')
    get "/wkworkforce/projects/#{project.id}"
    assert_response :success
    assert_includes response.body, project.name

    get '/wkworkforce/reports'
    assert_response :success
    assert_includes response.body, 'Workforce utilization'

    requisition = WkRecruitmentRequisition.create!(:title => 'Senior Backend Engineer', :status => 'open')
    candidate = WkRecruitmentCandidate.create!(:first_name => 'Alex', :last_name => 'Morgan', :email => 'alex@example.com')
    application = WkRecruitmentApplication.create!(:requisition_id => requisition.id, :candidate_id => candidate.id,
                                                   :status => 'active', :applied_on => Date.current)
    get "/wkrecruitment/candidates/#{candidate.id}"
    assert_response :success
    assert_includes response.body, 'Alex Morgan'
    assert_includes response.body, 'Senior Backend Engineer'
    get "/wkrecruitment/applications/#{application.id}"
    assert_response :success
    assert_includes response.body, 'Alex Morgan'
  end

  test 'an unknown record answers 404' do
    %w[/wkholidayadmin/groups/99999999 /wkpublicholiday/calendars/99999999 /wkhrdocument/99999999
       /wktraining/catalog/99999999 /wkperformance/plans/99999999 /wkpayrolladmin/payslip_templates/99999999
       /wkrecruitment/candidates/99999999 /wkrecruitment/applications/99999999].each do |path|
      get path
      assert_response :not_found, "#{path} answered #{response.status}"
    end
  end

  test 'the leave balance detail page is reachable by its balance row id' do
    employee = create_test_user('detail_balance', false)
    leave_type = Issue.new(:subject => 'Annual leave', :project_id => Project.first.id,
                           :tracker_id => Tracker.first.id, :status_id => IssueStatus.first.id,
                           :priority_id => IssuePriority.first.id, :author_id => @admin.id)
    save_ignoring_fts(leave_type)
    row = WkUserLeave.create!(:user_id => employee.id, :issue_id => leave_type.id,
                              :balance => 25, :accrual_on => Date.current)
    get "/wkleaveadmin/balances/#{row.id}"
    assert_response :success
    assert_includes response.body, 'Annual leave'
    assert_includes response.body, employee.name
    get '/wkleaveadmin/balances/99999999'
    assert_response :not_found
  end
end
