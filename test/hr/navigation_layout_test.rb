require_relative '../wktime_test_helper'

# The navigation layout is chosen in the plugin settings (UI preferences): the
# scraped left sidebar shell, or the legacy Redmine top navigation bar.
class NavigationLayoutTest < WktimePagesTestCase
  def with_plugin_settings(values)
    previous = Setting.plugin_redmine_wktime
    Setting.plugin_redmine_wktime = (previous || {}).merge(values)
    yield
  ensure
    Setting.plugin_redmine_wktime = previous || {}
  end

  setup do
    ensure_builtin_groups
    @admin = sign_in(create_test_user('navlayout_admin', true))
    grant_erp_permission(@admin, 'A_EMP')
  end

  test 'the left sidebar shell is the default and renders the nav source' do
    with_plugin_settings('wktime_navigation_layout' => nil) do
      get '/wkaccess'
      assert_response :success
      assert_includes response.body, 'class="rhr-sidebar"'
      assert_includes response.body, 'id="rhr-nav"'
      assert_includes response.body, '<main class="rhr-main" id="rhr-main"'
    end
  end

  test 'the top navigation layout drops the sidebar nav source' do
    with_plugin_settings('wktime_navigation_layout' => 'top') do
      get '/wkaccess'
      assert_response :success
      assert_not_includes response.body, 'class="rhr-sidebar"'
      assert_not_includes response.body, 'class="rhr-app"'
      assert_includes response.body, 'id="main-menu"'
      assert_includes response.body, 'rhr/rhr'
    end
  end

  test 'the left layout hides the ERPmine module menu' do
    with_plugin_settings('wktime_navigation_layout' => 'left') do
      get '/wkuser/directory'
      assert_response :success
      assert_not_includes response.body, 'id="main-menu"'
    end
  end

  test 'the top layout keeps the ERPmine module menu' do
    with_plugin_settings('wktime_navigation_layout' => 'top') do
      get '/wkuser/directory'
      assert_response :success
      assert_includes response.body, 'id="main-menu"'
    end
  end

  test 'the left layout hides the Time and Expense module tabs' do
    ensure_issue_fixtures
    with_plugin_settings('wktime_navigation_layout' => 'left') do
      get '/wkexpense'
      assert_response :success
      assert_not_includes response.body, '<div class="tabs">'
    end
  end

  test 'the top layout keeps the module menu and HR tab strip on an HR page' do
    ensure_issue_fixtures
    %w[A_ATTEND V_REPORT A_PAYRL ADM_ERP].each { |perm| grant_erp_permission(@admin, perm) }
    with_plugin_settings('wktime_navigation_layout' => 'top') do
      get '/wkaccess'
      assert_response :success
      assert_includes response.body, 'id="main-menu"'
      assert_includes response.body, 'href="/wkdashboard"'
      assert_includes response.body, 'id="rhr-hr-tabs"'
      assert_includes response.body, 'href="/wkaccess"'
      assert_not_includes response.body, 'id="tab-wkproduct"'
      assert_not_includes response.body, 'class="rhr-sidebar"'
    end
  end

  test 'the top layout renders the HR tab strip on the HR hub' do
    with_plugin_settings('wktime_navigation_layout' => 'top') do
      get '/wkdashboard/hr_hub'
      assert_response :success
      assert_includes response.body, 'id="rhr-hr-tabs"'
      assert_includes response.body, 'href="/wkaccess"'
      assert_includes response.body, 'href="/wkdashboard/home"'
    end
  end

  test 'the left layout does not render the HR tab strip on the HR hub' do
    with_plugin_settings('wktime_navigation_layout' => 'left') do
      get '/wkdashboard/hr_hub'
      assert_response :success
      assert_not_includes response.body, 'id="rhr-hr-tabs"'
      assert_includes response.body, 'id="rhr-nav"'
    end
  end

  test 'the top layout renders the HR tab strip on the admin dashboards' do
    with_plugin_settings('wktime_navigation_layout' => 'top',
                         'wktime_enable_dashboards_module' => '1') do
      get '/wkdashboard'
      assert_response :success
      assert_includes response.body, 'id="rhr-hr-tabs"'
    end
  end

  test 'the left layout does not render the HR tab strip' do
    with_plugin_settings('wktime_navigation_layout' => 'left') do
      get '/wkuser/directory'
      assert_response :success
      assert_not_includes response.body, 'id="rhr-hr-tabs"'
    end
  end

  def sidebar_hrefs(body)
    start = body.index('id="rhr-nav"')
    finish = body.index('</nav>', start) || body.length
    seg = body[start...finish]
    hrefs = []
    idx = 0
    while (found = seg.index('<li><a href="', idx))
      from = found + '<li><a href="'.length
      to = seg.index('"', from)
      hrefs << seg[from...to]
      idx = to + 1
    end
    hrefs
  end

  def main_menu_hrefs(body)
    start = body.index('id="main-menu"')
    finish = body.index('</div>', start) || body.length
    seg = body[start...finish]
    hrefs = []
    idx = 0
    while (found = seg.index('href="', idx))
      from = found + 6
      to = seg.index('"', from)
      href = seg[from...to]
      hrefs << href unless href.start_with?('/assets/')
      idx = to + 1
    end
    hrefs
  end

  test 'the side nav carries the same ERPmine module entries as the module strip' do
    ensure_issue_fixtures
    %w[A_EMP V_REPORT M_BILL A_ACC_PRVLG A_PUR_PRVLG B_INV_PRVLG A_CRM_PRVLG ADM_ERP].each do |perm|
      grant_erp_permission(@admin, perm)
    end
    modules = {
      'wktime_enable_dashboards_module' => '1',
      'wktime_enable_time_module' => '1',
      'wktime_enable_expense_module' => '1',
      'wktime_enable_attendance_module' => '1',
      'wktime_enable_crm_module' => '1',
      'wktime_enable_billing_module' => '1',
      'wktime_enable_accounting_module' => '1',
      'wktime_enable_purchase_module' => '1',
      'wktime_enable_inventory_module' => '1',
      'wktime_enable_report_module' => '1',
      'wktime_enable_survey_module' => '1'
    }
    side = nil
    with_plugin_settings(modules.merge('wktime_navigation_layout' => 'left')) do
      get '/wkuser/directory'
      assert_response :success
      side = sidebar_hrefs(response.body)
    end
    menu = nil
    with_plugin_settings(modules.merge('wktime_navigation_layout' => 'top')) do
      get '/wkuser/directory'
      assert_response :success
      menu = main_menu_hrefs(response.body)
    end
    assert_operator menu.size, :>=, 9
    assert_equal [], menu - side
    assert_includes side, '/wkcrmenumeration'
  end

  test 'the side nav hides a disabled module entry' do
    with_plugin_settings('wktime_navigation_layout' => 'left', 'wktime_enable_billing_module' => '0') do
      get '/wkuser/directory'
      assert_response :success
      assert_not_includes sidebar_hrefs(response.body), '/wkinvoice'
    end
  end

  def rhr_tab_hrefs(body)
    start = body.index('id="rhr-hr-tabs"')
    return [] if start.nil?

    finish = body.index('</div>', start) || body.length
    seg = body[start...finish]
    hrefs = []
    idx = 0
    while (found = seg.index('<a ', idx))
      href_pos = seg.index('href="', found)
      if href_pos.nil?
        idx = found + 3
        next
      end
      from = href_pos + 6
      to = seg.index('"', from)
      hrefs << seg[from...to]
      idx = to + 1
    end
    hrefs
  end

  def all_modules
    {
      'wktime_enable_dashboards_module' => '1',
      'wktime_enable_time_module' => '1',
      'wktime_enable_expense_module' => '1',
      'wktime_enable_attendance_module' => '1',
      'wktime_enable_crm_module' => '1',
      'wktime_enable_billing_module' => '1',
      'wktime_enable_accounting_module' => '1',
      'wktime_enable_purchase_module' => '1',
      'wktime_enable_inventory_module' => '1',
      'wktime_enable_report_module' => '1',
      'wktime_enable_survey_module' => '1',
      'wktime_enable_skills_module' => '1',
      'wktime_enable_referrals_module' => '1',
      'wktime_enable_shift scheduling_module' => '1'
    }
  end

  test 'side nav and tab nav expose the same links' do
    ensure_issue_fixtures
    %w[A_EMP A_ATTEND V_REPORT M_BILL A_ACC_PRVLG A_PUR_PRVLG B_INV_PRVLG A_CRM_PRVLG
       ADM_ERP A_REFERRAL A_DEVICE].each do |perm|
      grant_erp_permission(@admin, perm)
    end
    side = nil
    with_plugin_settings(all_modules.merge('wktime_navigation_layout' => 'left')) do
      get '/wkuser/directory'
      assert_response :success
      side = sidebar_hrefs(response.body)
    end
    tab_links = nil
    with_plugin_settings(all_modules.merge('wktime_navigation_layout' => 'top')) do
      get '/wkuser/directory'
      assert_response :success
      tab_links = main_menu_hrefs(response.body) + rhr_tab_hrefs(response.body)
    end
    assert_equal side.sort.uniq, tab_links.sort.uniq
  end

  test 'the side nav gates legacy pages by their module' do
    with_plugin_settings('wktime_navigation_layout' => 'left',
                         'wktime_enable_skills_module' => '0') do
      get '/wkuser/directory'
      assert_response :success
      assert_not_includes sidebar_hrefs(response.body), '/wkskill'
    end
    with_plugin_settings('wktime_navigation_layout' => 'left',
                         'wktime_enable_skills_module' => '1') do
      get '/wkuser/directory'
      assert_response :success
      assert_includes sidebar_hrefs(response.body), '/wkskill'
    end
  end

  test 'the left layout keeps the module strip and module tabs off every module page' do
    ensure_issue_fixtures
    with_plugin_settings(all_modules.merge('wktime_navigation_layout' => 'left')) do
      ['/wkcrmenumeration', '/wkcrmdashboard', '/wkinvoice', '/wkreport', '/wkproduct',
       '/wkgrouppermission', '/wklocation', '/wkgltransaction', '/wkrfq'].each do |path|
        get path
        assert_response :success, "GET #{path} failed"
        assert_not_includes response.body, 'id="main-menu"', "#{path} rendered the module strip in the left layout"
        assert_includes response.body, 'class="rhr-sidebar"', "#{path} rendered no sidebar in the left layout"
        assert_not_includes response.body, '<div class="tabs">', "#{path} rendered module tabs in the left layout"
      end
    end
  end

  test 'the top layout keeps the module strip and no sidebar on the same module pages' do
    ensure_issue_fixtures
    with_plugin_settings(all_modules.merge('wktime_navigation_layout' => 'top')) do
      ['/wkcrmenumeration', '/wkcrmdashboard', '/wkinvoice', '/wkreport', '/wkproduct'].each do |path|
        get path
        assert_response :success, "GET #{path} failed"
        assert_includes response.body, 'id="main-menu"', "#{path} rendered no module strip in the top layout"
        assert_not_includes response.body, 'id="rhr-nav-source"', "#{path} rendered a sidebar in the top layout"
      end
    end
  end

  test 'the sidebar shell matches ERPmine pages by URL segment' do
    with_plugin_settings('wktime_navigation_layout' => 'left') do
      get '/wkuser/directory'
      assert_response :success
      assert_includes response.body, 'var hrTokens = ["wkaccess"'
      assert_includes response.body, '"wk_expense_entries"'
      assert_includes response.body, '"pay"'
      assert_includes response.body, 'segments.indexOf(t) !== -1'
      assert WktimeHrNav.shell_controller?('wkcrmenumeration')
      assert_not WktimeHrNav.shell_controller?('wkmcp')
    end
  end

  test 'the setting is offered on the UI preferences tab' do
    get '/settings/plugin/redmine_wktime'
    assert_response :success
    assert_includes response.body, 'settings[wktime_navigation_layout]'
    assert_includes response.body, 'Left-nav (HR sidebar)'
    assert_includes response.body, 'Top-nav (Redmine top menu)'
    assert_includes response.body, 'settings[wktime_hr_webhooks]'
  end

  test 'the webhook switch is the plugin setting, with the old row as fallback' do
    with_plugin_settings('wktime_hr_webhooks' => '1') { assert WkHrWebhook.enabled? }
    with_plugin_settings('wktime_hr_webhooks' => '0') { assert_not WkHrWebhook.enabled? }
    previous = Setting.plugin_redmine_wktime
    Setting.plugin_redmine_wktime = (previous || {}).except('wktime_hr_webhooks')
    begin
      WkSetting.where(:name => 'wktime_hr_webhooks_enabled').delete_all
      assert_not WkHrWebhook.enabled?
      WkSetting.create!(:name => 'wktime_hr_webhooks_enabled', :value => '1')
      assert WkHrWebhook.enabled?
    ensure
      Setting.plugin_redmine_wktime = previous || {}
    end
  end
end

class DirectoryExportTest < WktimePagesTestCase
  setup do
    ensure_builtin_groups
    @admin = sign_in(create_test_user('direxp_admin', true))
    grant_erp_permission(@admin, 'A_EMP')
  end

  test 'the directory offers Export CSV next to New employee' do
    get '/wkuser/directory'
    assert_response :success
    assert_includes response.body, 'Export CSV'
    assert_includes response.body, 'New employee'
  end

  test 'the CSV has a header row and the employee rows' do
    employee = create_test_user('direxp_emp', false, 'E-CSV-1')
    get '/wkuser/directory.csv'
    assert_response :success
    assert_includes response.body.lines.first, 'employee_number,first_name,last_name,login,work_email'
    row = response.body.lines.find { |line| line.include?('E-CSV-1') }
    assert_not_nil row
    assert_includes row, employee.login
  end
end
