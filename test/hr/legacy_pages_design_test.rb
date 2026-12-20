require_relative '../wktime_test_helper'

# The seven legacy ERPmine HR pages that have no scrap page of their own: they
# render in the HR design (topbar heading, rhr cards and tables), not in the old
# fieldset / table.list markup.
class LegacyHrPagesDesignTest < WktimePagesTestCase
  LEGACY_PAGES = ['/wkattendance', '/wkattendance/clockindex', '/wkleaverequest',
                  '/wkscheduling', '/wkskill', '/wkreferrals', '/wkdevices'].freeze

  setup do
    ensure_builtin_groups
    @admin = sign_in(create_test_user('legacy_admin', true))
    %w[A_EMP A_ATTEND A_SKILL S_SHIFT E_SHIFT A_DEVICE].each { |p| grant_erp_permission(@admin, p) }
    @previous_settings = Setting.plugin_redmine_wktime
    Setting.plugin_redmine_wktime = (@previous_settings || {}).merge(
      'wktime_enable_skills_module' => '1',
      'wktime_enable_shift scheduling_module' => '1',
      'wktime_enable_referrals_module' => '1',
      'wktime_enable_attendance_module' => '1'
    )
  end

  teardown do
    Setting.plugin_redmine_wktime = @previous_settings || {}
  end

  test 'the legacy HR pages render in the HR design' do
    LEGACY_PAGES.each do |path|
      get path
      assert_response :success, path
      assert_includes response.body, 'rhr-topbar', path
      assert_includes response.body, '<h1', path
      assert_not_includes response.body, '<fieldset', path
      assert_not_includes response.body, 'class="list"', path
    end
  end
end
