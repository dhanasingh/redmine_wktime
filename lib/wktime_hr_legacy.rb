# frozen_string_literal: true

# The HR screens that still have an ERPmine classic screen in the plugin. The
# Modern/Legacy switch of those screens travels between the two routes: the
# modern rhr screen and the ERPmine screen that renders the same feature.
#
# A screen only belongs here when both sides exist and render:
#   * the modern side is the rhr screen of the HR navigation;
#   * the legacy side is the ERPmine view shipped with the plugin.
module WktimeHrLegacy
  PAIRS = {
    '/wkdashboard/my_dashboard' => '/wkdashboard/employee_dashboard',
    '/wkmyattendance' => '/wktime',
    '/wkattendance' => '/wkattendance/edit',
    '/wkattendance/clockindex' => '/wkattendance/clockedit',
    '/wkleaveadmin' => '/wkattendance/leavesettings',
    '/wkhrimport' => '/wk_attendances/new',
    '/wkpayroll' => '/wkpayroll/usrsettingsindex',
    '/wkuser/directory' => '/wkuser',
    '/wkleaverequest/calendar' => '/wkleaverequest/calendar_legacy'
  }.freeze

  # ERPmine's classic screens are parameter driven: leave accruals and the
  # clock summary open on the signed in user and the first day of the period.
  def self.legacy_url_for(modern_path, user)
    legacy = PAIRS[modern_path.to_s.chomp('/')]
    return nil if legacy.nil?

    case modern_path.to_s.chomp('/')
    when '/wkattendance'
      "#{legacy}?user_id=#{user.id}&accrual_on=#{Date.today.beginning_of_month}"
    when '/wkattendance/clockindex'
      "#{legacy}?user_id=#{user.id}&date=#{Date.today}"
    else
      legacy
    end
  end

  # The modern screen of a legacy ERPmine screen, when it has one.
  def self.modern_for(legacy_path)
    PAIRS.key(legacy_path.to_s.chomp('/'))
  end

  def self.pair_for(path)
    key = path.to_s.chomp('/')
    if PAIRS.key?(key)
      { :modern => key, :legacy => PAIRS[key] }
    else
      modern = PAIRS.key(key)
      modern.nil? ? nil : { :modern => modern, :legacy => key }
    end
  end
end
