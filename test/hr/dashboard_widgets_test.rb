require_relative '../wktime_test_helper'

# Phase 1 of the gap plan: the Project & Workforce dashboard, the per-card
# fragment/export endpoints and the holiday occurrence page.
class DashboardWidgetsTest < WktimePagesTestCase
  setup do
    ensure_builtin_groups
    @admin = sign_in(create_test_user('wfx_admin', true))
  end

  test 'the Project & Workforce dashboard renders its four cards' do
    get '/wkdashboard/workforce'
    assert_response :success
    assert_includes response.body, 'data-rhr-dashboard="workforce"'
    assert_includes response.body, 'Team utilization this week'
    assert_includes response.body, 'Open leave conflicts'
    assert_includes response.body, 'Team workload this week'
    assert_includes response.body, 'Overallocated in the next 4 weeks'
    assert_includes response.body, 'data-widget="wf_utilization"'
    assert_includes response.body, 'data-widget="wf_overallocated"'
    assert_includes response.body, 'href="/wkdashboard/workforce"'
  end

  test 'the workforce dashboard is in the layout registry and the admin page' do
    assert_includes WkDashboardLayout::DASHBOARDS, 'workforce'
    assert_equal %w[wf_utilization wf_open_conflicts wf_team_load wf_overallocated],
                 WkDashboardLayout::WIDGETS['workforce']
    role = WkHrRole.create!(:name => 'Workforce Planner', :permissions => '')
    get '/wkdashboard/admin'
    assert_response :success
    assert_includes response.body, "defaults[#{role.id}]"
    assert_includes response.body, 'value="workforce"'
    assert_includes response.body, 'Project &amp; Workforce'
  end

  test 'a layout on the workforce dashboard reorders its cards' do
    layout = { :desktop => [{ :w => 'wf_overallocated', :s => 12 }, { :w => 'wf_utilization', :s => 6 }],
               :tablet => [] }.to_json
    post '/wkdashboard/layout', :params => { :dashboard => 'workforce', :layout => layout },
                                :xhr => true, :headers => { 'Accept' => 'application/json' }
    assert_response :success
    get '/wkdashboard/workforce'
    assert_includes response.body, 'id="rhr-card-wf_overallocated"'
    assert_includes response.body, '--od:0;'
  end

  test 'a card body is served as its own fragment without the card wrapper' do
    get '/wkdashboard/widgets/hr_admin/pending_approvals'
    assert_response :success
    assert_includes response.body, 'rhr-dash-state'
    assert_not_includes response.body, '<section'
    assert_not_includes response.body, 'rhr-dash-card-head'
  end

  test 'a long card is paged and carries its pager links' do
    issue = create_leave_type_issue('Annual leave')
    11.times do |i|
      report = create_test_user("wfx_report_#{i}", false)
      report.update_column(:parent_id, @admin.id)
      WkLeaveReq.create!(:user_id => report.id, :leave_type_id => issue.id,
                         :start_date => Date.current.beginning_of_day, :end_date => Date.current.end_of_day,
                         :status => 'N')
    end
    get '/wkdashboard/manager'
    assert_response :success
    assert_includes response.body, '1 / 2'
    assert_includes response.body, 'data-rhr-dash-page'
    assert_includes response.body, 'page=2'
    get '/wkdashboard/widgets/manager/team_leave_approvals', :params => { :page => 2 }
    assert_response :success
    assert_includes response.body, '2 / 2'
    assert_includes response.body, 'page=1'
  end

  test 'every card emits its own data-src, refresh interval and export links' do
    get '/wkdashboard/hr_admin'
    assert_response :success
    body = response.body
    assert_includes body, 'id="rhr-card-pending_approvals"'
    assert_includes body, 'data-src="/wkdashboard/widgets/hr_admin/pending_approvals"'
    assert_includes body, 'data-refresh="300"'
    assert_includes body, 'data-rhr-refresh'
    assert_includes body, 'aria-labelledby="rhr-cardh-pending_approvals"'
    assert_includes body, '--om:0'
    # The scraped cards carry the CSV / PDF tools only where the widget has rows to export.
    assert_includes body, '/wkdashboard/widgets/hr_admin/workforce_by_department/export?fmt=csv'
    assert_includes body, '/wkdashboard/widgets/hr_admin/workforce_by_department/export?fmt=pdf'
    assert_not_includes body, '/wkdashboard/widgets/hr_admin/pending_approvals/export?fmt=csv'
  end

  test 'a card exports as CSV and PDF' do
    get '/wkdashboard/widgets/hr_admin/pending_approvals/export', :params => { :fmt => 'csv' }
    assert_response :success
    assert_includes response.media_type, 'text/csv'
    assert_includes response.body, 'measure,value'
    assert_includes response.body, 'Leave requests'
    get '/wkdashboard/widgets/hr_admin/pending_approvals/export', :params => { :fmt => 'pdf' }
    assert_response :success
    assert_equal 'application/pdf', response.media_type
    get '/wkdashboard/hr_admin', :params => { :format => 'pdf' }
    assert_response :success
    assert_equal 'application/pdf', response.media_type
  end

  test 'an unknown card or a card the user may not see is refused' do
    get '/wkdashboard/widgets/hr_admin/not_a_card'
    assert_response :forbidden
    get '/wkdashboard/widgets/nowhere/pending_approvals'
    assert_response :forbidden
    get '/wkdashboard/widgets/hr_admin/pending_approvals/export'
    assert_response :success
    sign_in(create_test_user('wfx_plain', false))
    get '/wkdashboard/widgets/hr_admin/pending_approvals'
    assert_response :forbidden
    get '/wkdashboard/widgets/employee/my_attendance'
    assert_response :success
  end

  test 'the Performance and Recruitment dashboards render their cards' do
    assert_equal 12, WkDashboardLayout::WIDGETS['performance'].size
    assert_equal 11, WkDashboardLayout::WIDGETS['recruitment'].size
    %w[performance recruitment].each { |kind| assert_includes WkDashboardLayout::DASHBOARDS, kind }
    get '/wkdashboard/performance'
    assert_response :success
    assert_includes response.body, 'data-rhr-dashboard="performance"'
    assert_includes response.body, 'id="rhr-card-perf_active_cycles"'
    assert_includes response.body, 'id="rhr-card-perf_overdue"'
    assert_includes response.body, 'data-src="/wkdashboard/widgets/performance/perf_overdue"'
    get '/wkdashboard/recruitment'
    assert_response :success
    assert_includes response.body, 'data-rhr-dashboard="recruitment"'
    assert_includes response.body, 'id="rhr-card-rec_open_positions"'
    assert_includes response.body, 'id="rhr-card-rec_rejected"'
  end

  test 'all nine dashboards are offered on the dashboard switcher and the admin page' do
    get '/wkdashboard/performance'
    assert_response :success
    assert_equal 9, WkDashboardLayout::DASHBOARDS.size
    WkDashboardLayout::DASHBOARD_LABELS.each_value do |label|
      assert_includes response.body, CGI.escapeHTML(label)
    end
    role = WkHrRole.create!(:name => 'Performance Lead', :permissions => '')
    get '/wkdashboard/admin'
    assert_includes response.body, "defaults[#{role.id}]"
    assert_includes response.body, 'value="performance"'
    assert_includes response.body, 'value="recruitment"'
  end

  test 'the overdue appraisals card pages its rows' do
    cycle = WkPerformanceCycle.create!(:name => 'H2 2026 review', :status => 'active')
    11.times do |i|
      employee = create_test_user("wfx_perf_#{i}", false)
      WkPerformanceReview.create!(:cycle_id => cycle.id, :employee_id => employee.id, :kind => 'self',
                                  :status => 'draft', :due_on => Date.current - 30)
    end
    get '/wkdashboard/performance'
    assert_response :success
    assert_includes response.body, '1 / 2'
    assert_includes response.body, 'data-rhr-dash-page'
    get '/wkdashboard/widgets/performance/perf_overdue', :params => { :page => 2 }
    assert_response :success
    assert_includes response.body, '2 / 2'
    assert_includes response.body, '30 days overdue'
    get '/wkdashboard/widgets/performance/perf_overdue/export', :params => { :fmt => 'csv' }
    assert_response :success
    assert_includes response.body, '30 days overdue'
  end

  test 'the recruitment cards read the application pipeline' do
    stage = WkRecruitmentStage.create!(:name => 'Screening', :stage_kind => 'screening', :sort_order => 1)
    requisition = WkRecruitmentRequisition.create!(:title => 'Senior Backend Engineer', :status => 'open', :headcount => 2)
    candidate = WkRecruitmentCandidate.create!(:first_name => 'Alex', :last_name => 'Morgan', :source => 'referral')
    WkRecruitmentApplication.create!(:requisition_id => requisition.id, :candidate_id => candidate.id,
                                     :stage_id => stage.id, :status => 'active', :applied_on => Date.current)
    get '/wkdashboard/widgets/recruitment/rec_open_positions'
    assert_response :success
    assert_includes response.body, 'Headcount of 1 open or on-hold requisitions'
    get '/wkdashboard/widgets/recruitment/rec_pipeline'
    assert_response :success
    assert_includes response.body, 'Screening'
    get '/wkdashboard/widgets/recruitment/rec_sources'
    assert_response :success
    assert_includes response.body, 'referral'
  end

  test 'every dashboard renders every one of its cards with a fragment endpoint' do
    paths = { 'hr_admin' => 'hr_admin', 'hr_operations' => 'hr_operations', 'executive' => 'executive',
              'finance' => 'finance', 'manager' => 'manager', 'employee' => 'my_dashboard',
              'workforce' => 'workforce', 'performance' => 'performance', 'recruitment' => 'recruitment' }
    assert_equal 110, WkDashboardLayout::WIDGETS.values.sum(&:size)
    paths.each do |kind, action|
      get "/wkdashboard/#{action}"
      assert_response :success, "GET /wkdashboard/#{action} failed"
      WkDashboardLayout::WIDGETS[kind].each do |key|
        assert_includes response.body, %(id="rhr-card-#{key}"), "#{kind}/#{key} is not on the dashboard"
        assert WkDashboardWidgets::TITLES.key?(key), "#{key} has no registry entry"
      end
    end
    WkDashboardLayout::WIDGETS.flat_map { |kind, keys| keys.map { |key| [kind, key] } }.uniq.each do |kind, key|
      get "/wkdashboard/widgets/#{kind}/#{key}"
      assert_response :success, "fragment #{kind}/#{key} failed"
      get "/wkdashboard/widgets/#{kind}/#{key}/export", :params => { :fmt => 'csv' }
      assert_response :success, "export #{kind}/#{key} failed"
    end
  end

  test 'the HR admin employment status filter narrows the workforce cards' do
    active = create_test_user('wfx_active', false)
    WkUser.find_or_initialize_by(:user_id => active.id).update!(:join_date => Date.current - 400)
    exited = create_test_user('wfx_exited', false)
    WkUser.find_or_initialize_by(:user_id => exited.id).update!(:join_date => Date.current - 400,
                                                                :termination_date => Date.current - 5)
    get '/wkdashboard/hr_admin', :params => { :employment_status => 'exited' }
    assert_response :success
    assert_includes response.body, 'name="employment_status"'
    get '/wkdashboard/widgets/hr_admin/workforce_exits', :params => { :employment_status => 'exited' }
    assert_response :success
    assert_includes response.body, 'Left between'
    get '/wkdashboard/hr_admin', :params => { :employment_status => 'active', :department_id => '999999' }
    assert_response :success
  end

  test 'the finance payroll period and currency filters reach the payslip cards' do
    period = WkPayrollPeriod.create!(:name => 'Jan 2027', :starts_on => Date.new(2027, 1, 1), :ends_on => Date.new(2027, 1, 31))
    employee = create_test_user('wfx_paid', false)
    WkPayslip.create!(:user_id => employee.id, :period_name => period.name, :gross => 5000, :deductions => 500, :net => 4500,
                      :status => 'issued', :currency => 'EUR')
    get '/wkdashboard/finance'
    assert_response :success
    assert_includes response.body, 'name="payroll_period_id"'
    assert_includes response.body, 'name="currency"'
    assert_includes response.body, 'Jan 2027'
    assert_includes response.body, 'EUR'
    get '/wkdashboard/widgets/finance/payroll_total', :params => { :payroll_period_id => period.id, :currency => 'EUR' }
    assert_response :success
    get '/wkdashboard/widgets/finance/payroll_total', :params => { :payroll_period_id => period.id, :currency => 'USD' }
    assert_response :success
  end

  test 'the holiday occurrence page shows the date, repeat rule and calendars' do
    holiday = WkPublicHoliday.create!(:holiday_date => Date.new(2027, 1, 3), :description => 'Company anniversary')
    calendar = WkHolidayCalendar.create!(:name => 'Company events and closures', :year => Date.current.year)
    get "/wkholidayadmin/occurrences/#{holiday.id}"
    assert_response :success
    assert_includes response.body, 'Company anniversary'
    assert_includes response.body, 'Every year on the same date'
    assert_includes response.body, '1 day'
    assert_includes response.body, calendar.name
    assert_includes response.body, '/wkholidayadmin/holidays/' + holiday.id.to_s
    get "/wkholidayadmin/occurrences/#{holiday.id}", :params => { :year => 2027 }
    assert_response :success
    assert_includes response.body, '2027'
  end

  test 'the holiday occurrence page is refused without the HR admin permission and 404s for an unknown id' do
    sign_in(create_test_user('wfx_plain_occ', false))
    holiday = WkPublicHoliday.create!(:holiday_date => Date.new(2027, 2, 1), :description => 'Founders day')
    get "/wkholidayadmin/occurrences/#{holiday.id}"
    assert_response :forbidden
    sign_in(@admin)
    get '/wkholidayadmin/occurrences/99999999'
    assert_response :not_found
  end
end
