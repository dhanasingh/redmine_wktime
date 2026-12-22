require_relative '../wktime_test_helper'

# The HR design system (rhr-*) ported from the scraped redmine_hr layout: the
# assets, the sprite and the sidebar nav must load on HR pages and stay off the
# rest of ERPmine.
class RhrDesignTest < WktimePagesTestCase
  setup do
    ensure_builtin_groups
    @admin = sign_in(create_test_user('rhr_admin', true))
    grant_erp_permission(@admin, 'A_EMP', 'HR')
  end

  test 'the rhr design assets are linked on an HR page' do
    get '/wkuser/directory'
    assert_response :success
    assert_includes response.body, 'rhr/rhr'
    assert_includes response.body, 'rhr_attendance'
    assert_includes response.body, 'rhr_workforce'
    assert_includes response.body, 'rhr-i-home'
    assert_includes response.body, 'class="rhr-sidebar"'
  end

  test 'the sidebar nav carries the scraped HR items with our routes' do
    get '/wkuser/directory'
    assert_response :success
    assert_includes response.body, 'My leave'
    assert_includes response.body, '/wkleaverequest/my_leave'
  end


  test 'the directory page is rendered in the rhr design markup' do
    emp = create_test_user('rhr_dir_emp', false, 'E-RHR-1')
    get '/wkuser/directory'
    assert_response :success
    assert_includes response.body, 'rhr-topbar'
    assert_includes response.body, 'rhr-filters'
    assert_includes response.body, 'rhr-table'
    assert_includes response.body, 'rhr-person-name'
    assert_includes response.body, 'rhr-pill'
    assert_includes response.body, emp.name
  end

  test 'the design bridge stylesheet is linked' do
    get '/wkuser/directory'
    assert_response :success
    assert_includes response.body, 'rhr_bridge'
  end

  test 'access, webhooks, audit, branding, documents and expense finance get the rhr shell' do
    ensure_issue_fixtures
    %w[A_EMP A_ATTEND V_REPORT A_PAYRL ADM_ERP B_CRM_PRVLG A_CRM_PRVLG].each do |perm|
      grant_erp_permission(@admin, perm)
    end
    ['/wkaccess', '/wkwebhooks', '/wkaudit', '/wkbranding',
     '/wkhrdocument', '/wkexpenseadmin/finance',
     '/wkaccess/roles/new', '/wkwebhooks/new'].each do |path|
      get path
      assert_response :success, "#{path} answered #{response.status}"
      assert_includes response.body, 'rhr/rhr', "#{path} is missing the rhr stylesheet"
      assert_includes response.body, 'class="rhr-sidebar"', "#{path} is missing the sidebar"
      assert_includes response.body, 'class="rhr-app"', "#{path} is not in the shell"
    end
  end

  test 'every HR sidebar link is covered by the rhr shell prefix list' do
    get '/wkuser/directory'
    assert_response :success
    body = response.body
    start = body.index('var hrTokens')
    finish = body.index('];', start) || -1
    assert_operator finish, :>, 0, 'hrTokens is missing from the rhr shell'
    tokens = JSON.parse(body[(body.index('[', start))...(body.index(';', start))])

    nav_start = body.index('id="rhr-nav"')
    assert_not_nil nav_start, 'the sidebar nav is missing'
    nav = body[nav_start...(body.index('</nav>', nav_start) || body.length)]
    hrefs = []
    index = 0
    while (found = nav.index('href="', index))
      from = found + 6
      to = nav.index('"', from)
      href = nav[from...to]
      hrefs << href if href.start_with?('/')
      index = to + 1
    end
    assert_operator hrefs.size, :>=, 30
    hr_paths = WktimeHrNav.items.map { |item| item[:path] }
    hr_hrefs = hrefs.select { |href| hr_paths.include?(href) }
    uncovered = hr_hrefs.reject { |href| href.split('/').any? { |seg| tokens.include?(seg) } }
    assert_equal [], uncovered

    ensure_issue_fixtures
    %w[A_EMP A_ATTEND V_REPORT A_PAYRL ADM_ERP B_CRM_PRVLG A_CRM_PRVLG A_REFERRAL A_DEVICE].each do |perm|
      grant_erp_permission(@admin, perm)
    end
    previous_settings = Setting.plugin_redmine_wktime
    Setting.plugin_redmine_wktime = (previous_settings || {}).merge(
      'wktime_enable_skills_module' => '1', 'wktime_enable_referrals_module' => '1',
      'wktime_enable_shift scheduling_module' => '1'
    )
    hr_hrefs.uniq.each do |href|
      get href
      assert_response :success, "#{href} answered #{response.status}"
      assert_includes response.body, 'rhr/rhr', "#{href} has no rhr stylesheet"
      assert_includes response.body, 'class="rhr-sidebar"', "#{href} has no sidebar"
    end
  ensure
    Setting.plugin_redmine_wktime = previous_settings if previous_settings
  end


  test 'my leave and my attendance pages are in the rhr design markup' do
    get '/wkleaverequest/my_leave'
    assert_response :success
    assert_includes response.body, 'rhr-topbar'
    assert_includes response.body, 'rhr-card'
    get '/wkmyattendance'
    assert_response :success
    assert_includes response.body, 'rhr-topbar'
    assert_includes response.body, 'rhr-card'
    assert_includes response.body, 'rhr-card-head'
    assert_includes response.body, 'rhr-att-pill'
  end


  test 'the HR reports index is in the rhr design markup' do
    get '/wkhrreport'
    assert_response :success
    assert_includes response.body, 'rhr-topbar'
    assert_includes response.body, 'rhr-card'
    assert_includes response.body, 'rhr-grid'
  end


  test 'the HR imports and performance indexes are in the rhr design markup' do
    get '/wkhrimport'
    assert_response :success
    assert_includes response.body, 'rhr-topbar'
    assert_includes response.body, 'rhr-card'
    get '/wkperformance'
    assert_response :success
    assert_includes response.body, 'rhr-topbar'
    assert_includes response.body, 'rhr-card'
  end


  test 'the announcements index is in the rhr design markup' do
    get '/wkannouncement'
    assert_response :success
    assert_includes response.body, 'rhr-topbar'
    assert_includes response.body, 'rhr-card'
  end


  test 'the HR hub pages are in the rhr design markup' do
    # One record per hub, so the hub tables render.
    WkCompensationComponent.create!(:code => 'RHRC', :name => 'Design component')
    WkRecruitmentRequisition.create!(:title => 'Design requisition', :status => 'open', :headcount => 1)
    WkAttendancePolicy.create!(:name => 'Design policy')
    WkLeavePolicy.create!(:name => 'Design leave policy')
    WkPayrollGroup.create!(:name => 'Design payroll group')
    WkPayslip.create!(:user_id => @admin.id, :period_name => 'Design period', :gross => 1, :deductions => 0,
                      :net => 1, :status => 'issued', :issued_on => Date.current)
    ['/wkcompensation', '/wkrecruitment', '/wkattendanceadmin', '/wkworkforce', '/wkpayrolladmin'].each do |path|
      get path
      assert_response :success, "#{path} answered #{response.status}"
      assert_includes response.body, 'rhr-topbar'
      assert_includes response.body, 'rhr-table'
    end
    # Leave setup is the leave types list; with no leave type it shows the
    # empty state the scrap page has (no table), so it carries the tabs.
    get '/wkleaveadmin'
    assert_response :success
    assert_includes response.body, 'rhr-topbar'
    assert_includes response.body, 'rhr-tabs'
  end


  test 'my payslips page is in the rhr design markup' do
    get '/wkmypayslip'
    assert_response :success
    assert_includes response.body, 'rhr-topbar'
    assert_includes response.body, 'rhr-card'
  end


  test 'the public holidays page is in the rhr design markup' do
    get '/wkpublicholiday'
    assert_response :success
    assert_includes response.body, 'rhr-topbar'
  end



  test 'the app shell is rendered server side inside the content column' do
    get '/wkuser/directory'
    assert_response :success
    assert_includes response.body, '<div class="rhr-app" data-theme="light">'
    assert_includes response.body, '<main class="rhr-main" id="rhr-main" tabindex="-1">'
    # inside #content, so Redmine's own top menu, header and content column stay
    assert_operator response.body.index('<div id="content">'), :<, response.body.index('class="rhr-app"')
    assert_operator response.body.index('class="rhr-app"'), :<, response.body.index('<div id="footer">')
    # the view no longer carries a second main element
    assert_equal 1, response.body.scan('id="rhr-main"').size
    assert_equal 1, response.body.scan('class="rhr-sidebar"').size
  end

  test 'the design is not loaded on a non HR page' do
    get '/my/page'
    assert_response :success
    assert_not_includes response.body, 'rhr-sidebar'
  end
end
