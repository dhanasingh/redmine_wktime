require_relative '../wktime_test_helper'

# The scraped HR pages each carry one page heading in the content topbar. These
# are the 40 sidebar pages; the expected text is the heading on the scrap page.
class PageHeadingsTest < WktimePagesTestCase
  setup do
    ensure_builtin_groups
    ensure_issue_fixtures
    @admin = sign_in(create_test_user('pageheadings_admin', true))
    grant_erp_permission(@admin, 'A_EMP')
    @previous_settings = Setting.plugin_redmine_wktime
    Setting.plugin_redmine_wktime = (@previous_settings || {}).merge('wktime_enable_expense_module' => '1', 'wktime_enable_time_module' => '1')
  end

  teardown do
    Setting.plugin_redmine_wktime = @previous_settings || {}
  end

  HEADINGS = {
    '/wkuser/profile' => 'My profile',
    '/wkuser/directory' => 'Directory',
    '/wkuser/organization' => 'Organization',
    '/wkleaverequest/my_leave' => 'My leave',
    '/wkuser/onboarding' => 'My tasks',
    '/wkattendance/requests' => 'Attendance requests',
    '/wkleaverequest/approvals' => 'Approvals',
    '/wkonboarding/checklists' => 'Checklists',
    '/wkexpense' => 'Expenses',
    '/wkmypayslip' => 'My payslips',
    '/wkworkforce' => 'Workforce overview',
    '/wkannouncement' => 'Announcements',
    '/wkhrdocument' => 'Documents',
    '/wkplanner' => 'Resource Planner',
    '/wkattendanceadmin/team' => 'Team attendance',
    '/wkrecruitment/jobs' => 'Internal jobs',
    '/wkperformance' => 'Performance',
    '/wkrecruitment' => 'Recruitment',
    '/wktraining' => 'My training',
    '/wkperformance/plans' => 'Improvement plans',
    '/wkhrreport' => 'Reports',
    '/wkleaveadmin' => 'Leave setup',
    '/wkholidayadmin' => 'Holiday setup',
    '/wkattendanceadmin' => 'Attendance setup',
    '/wkperformance/cycles' => 'Review cycles',
    '/wkrecruitment/requisitions' => 'Recruitment setup',
    '/wktraining/admin' => 'Training administration',
    '/wkexpenseadmin/finance' => 'Expense finance',
    '/wkpayroll' => 'Payroll',
    '/wkcompensation' => 'Compensation',
    '/wkpayrolladmin' => 'Payslips',
    '/wkhrimport' => 'Import',
    '/wkonboarding/templates' => 'Checklist templates',
    '/wkaccess' => 'Access',
    '/wkwebhooks' => 'Webhooks',
    '/wkaudit' => 'Audit log',
    '/wkdashboard/admin' => 'Dashboards',
    '/wkbranding' => 'Branding'
  }.freeze

  # The three pages whose scrap heading names the signed in user.
  USER_HEADINGS = {
    '/wkuser/profile' => '[USER_NAME]',
    '/wkmyattendance' => 'Attendance of [USER_NAME]',
    '/wkpublicholiday' => 'Holidays of [USER_NAME]'
  }.freeze

  HEADINGS.merge(USER_HEADINGS).each do |path, heading|
    test "heading of #{path}" do
      get path
      assert_response :success
      expected = heading.gsub('[USER_NAME]', @admin.name)
      headings = response.body.scan(%r{<h1[^>]*>(.*?)</h1>}m).flatten
                         .map { |h| h.gsub(/\s+/, ' ').strip }
      assert_equal expected, headings.reject { |h| h == 'Redmine' }.first
    end
  end
end
