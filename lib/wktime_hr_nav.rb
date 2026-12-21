# frozen_string_literal: true

# The scraped HR navigation, shared by the HR sidebar (left navigation layout)
# and the HR tab strip (top navigation layout). One canonical list so the two
# layouts cannot drift apart.
module WktimeHrNav
  # Every ERPmine page shares the one navigation layout: in the left layout the
  # sidebar shell replaces the module strip, in the top layout the module strip
  # stays. The MCP endpoints are machine-only and stay out.
  SHELL_CONTROLLERS = %w[
    wkaccess wkaccount wkaccounting wkaccountproject wkaitest wkannouncement wkasset wkassetdepreciation
    wkattendance wkattendanceadmin wkattendancerequests wkattributegroup wkaudit wkbase wkbilling wkbrand
    wkbranding wkcompensation wkcontact wkcontract wkcrm wkcrmaccount wkcrmactivity wkcrmbulk wkcrmcontact
    wkcrmcontactissues wkcrmdashboard wkcrmduplicates wkcrmenumeration wkcrmimport wkcrmnotes wkcrmphotos
    wkcrmprojectsettings wkcrmqueries wkcrmrecentviews wkcrmreminders wkcrmtags wkdailylog wkdashboard
    wkdelivery wkdevices wkdocument wkemployeeasset wkorg wkemploymentchange wkexchangerate wkexpense wkexpenseadmin
    wkgltransaction wkgrouppermission wkholidayadmin wkhrdocument wkhrimport wkhrreport wkimportattendance
    wkinventory wkinvoice wklead wkleaveadmin wkleaverequest wkledger wklocation wklogmaterial wkmyattendance
    wkmypayslip wknotification wkonboarding wkopportunity wkorderentity wkpayment wkpaymentauthenticate
    wkpaymententity wkpayroll wkpayrolladmin wkperformance wkpg_base wkpg_ccavenue wkpg_paypal wkplanner
    wkproduct wkproductattribute wkproductcatagory wkproductitem wkproductmodel wkpublicholiday
    wkpurchaseorder wkqualification wkquote wkrecruitment wkreferrals wkreport wkrfq wksalesquote wkscheduling
    wkshift wkshipment wkskill wksupplieraccount wksuppliercontact wksupplierinvoice wksupplierorderentity
    wksupplierpayment wksurvey wktax wktime wktraining wkunitofmeasurement wkuser wkwebhooks wkworkforce
  ].freeze

  # URL segments that identify an ERPmine page for the sidebar shell. Every
  # controller name is a segment of its own URL; the project-scoped routes and
  # the payment portal live under other paths.
  SHELL_PATH_TOKENS = (SHELL_CONTROLLERS + %w[wk_expense_entries pay resource_planner]).freeze

  ITEMS = [
    { :label => 'Home', :path => '/wkdashboard/home', :icon => 'home' },
    { :label => 'My profile', :path => '/wkuser/profile', :icon => 'user' },
    { :label => 'Directory', :path => '/wkuser/directory', :icon => 'people' },
    { :label => 'Organization', :path => '/wkuser/organization', :icon => 'org' },
    { :label => 'My leave', :path => '/wkleaverequest/my_leave', :icon => 'umbrella' },
    { :label => 'My tasks', :path => '/wkuser/onboarding', :icon => 'check-square' },
    { :label => 'My attendance', :path => '/wkmyattendance', :icon => 'clock' },
    { :label => 'Attendance requests', :path => '/wkattendance/requests', :icon => 'clipboard' },
    { :label => 'Approvals', :path => '/wkleaverequest/approvals', :icon => 'check' },
    { :label => 'Checklists', :path => '/wkonboarding/checklists', :icon => 'list' },
    { :label => 'My expenses', :path => '/wkexpense', :icon => 'receipt', :expense => true },
    { :label => 'My payslips', :path => '/wkmypayslip', :icon => 'banknote' },
    { :label => 'Holidays', :path => '/wkpublicholiday', :icon => 'calendar-star' },
    { :label => 'Project & Workforce', :path => '/wkworkforce', :icon => 'briefcase' },
    { :label => 'Announcements', :path => '/wkannouncement', :icon => 'bell' },
    { :label => 'Documents', :path => '/wkhrdocument', :icon => 'file' },
    { :label => 'Team calendar', :path => '/wkplanner', :icon => 'calendar-grid' },
    { :label => 'Team attendance', :path => '/wkattendanceadmin/team', :icon => 'user-clock' },
    { :label => 'Internal jobs', :path => '/wkrecruitment/jobs', :icon => 'briefcase' },
    { :label => 'Performance', :path => '/wkperformance', :icon => 'target' },
    { :label => 'Recruitment', :path => '/wkrecruitment', :icon => 'briefcase' },
    { :label => 'My training', :path => '/wkuser/training', :icon => 'graduation' },
    { :label => 'Improvement plans', :path => '/wkperformance/plans', :icon => 'trending-up' },
    { :label => 'Reports', :path => '/wkhrreport', :icon => 'chart' },
    { :label => 'Leave setup', :path => '/wkleaveadmin', :icon => 'sliders', :admin => true, :gate => :attendance_admin },
    { :label => 'Holiday setup', :path => '/wkholidayadmin', :icon => 'calendar', :admin => true, :gate => :hr_admin },
    { :label => 'Attendance setup', :path => '/wkattendanceadmin', :icon => 'timer', :admin => true, :gate => :attendance_admin },
    { :label => 'Performance reviews', :path => '/wkperformance/cycles', :icon => 'clipboard', :admin => true, :gate => :hr_admin },
    { :label => 'Recruitment setup', :path => '/wkrecruitment/requisitions', :icon => 'user-plus', :admin => true, :gate => :hr_admin },
    { :label => 'Training administration', :path => '/wktraining', :icon => 'book', :admin => true, :gate => :hr_admin },
    { :label => 'Expense finance', :path => '/wkexpenseadmin/finance', :icon => 'coins', :expense => true, :admin => true, :gate => :expense_admin },
    { :label => 'Payroll', :path => '/wkpayroll', :icon => 'calculator', :admin => true, :gate => :payroll_admin },
    { :label => 'Compensation', :path => '/wkcompensation', :icon => 'percent', :admin => true, :gate => :comp_admin },
    { :label => 'Payslips', :path => '/wkpayrolladmin', :icon => 'file-stack', :admin => true, :gate => :attendance_admin },
    { :label => 'Import', :path => '/wkhrimport', :icon => 'upload', :admin => true, :gate => :hr_admin },
    { :label => 'Checklist templates', :path => '/wkonboarding/templates', :icon => 'copy', :admin => true, :gate => :hr_admin },
    { :label => 'Access', :path => '/wkaccess', :icon => 'shield', :admin => true, :gate => :hr_admin },
    { :label => 'Webhooks', :path => '/wkwebhooks', :icon => 'link', :admin => true, :gate => :hr_admin },
    { :label => 'Audit log', :path => '/wkaudit', :icon => 'history', :admin => true, :gate => :hr_admin },
    { :label => 'Dashboards', :path => '/wkdashboard/admin', :icon => 'layout', :admin => true, :gate => :dashboard_admin },
    { :label => 'Branding', :path => '/wkbranding', :icon => 'palette', :admin => true, :gate => :hr_admin },
    { :label => 'Leave', :path => '/wkattendance', :icon => 'calendar', :gate => :attendance },
    { :label => 'Leave Request', :path => '/wkleaverequest', :icon => 'file', :gate => :attendance },
    { :label => 'Clock', :path => '/wkattendance/clockindex', :icon => 'timer', :gate => :attendance },
    { :label => 'Scheduling', :path => '/wkscheduling', :icon => 'calendar-grid', :gate => :shift_scheduling },
    { :label => 'Skills', :path => '/wkskill', :icon => 'graduation', :gate => :skill },
    { :label => 'Referrals', :path => '/wkreferrals', :icon => 'user-plus', :gate => :referrals },
    { :label => 'Devices', :path => '/wkdevices', :icon => 'shield', :gate => :device }
  ].freeze

  # The employee-facing entries: everything above the Administration section.
  def self.items
    allowed_items.reject { |item| item[:admin] }
  end

  # The Administration section: the setup and configuration pages, shown only
  # to the users who hold the permission of that area.
  def self.admin_items
    allowed_items.select { |item| item[:admin] }
  end

  def self.allowed_items
    helper = Object.new.extend(WktimeHelper)
    ITEMS.select { |item| item_allowed?(item, helper) }
  end

  def self.shell_controller?(name)
    SHELL_CONTROLLERS.include?(name.to_s)
  end

  def self.top_layout?
    (::Setting.plugin_redmine_wktime || {})['wktime_navigation_layout'].to_s == 'top'
  end

  # The attendance clock of the whole site: the ERPmine header clock (legacy),
  # the HR floating dock (modern) or both.
  def self.attendance_clock_style
    ((::Setting.plugin_redmine_wktime || {})['wktime_attendance_clock'] || 'legacy').to_s
  end

  def self.legacy_clock?
    attendance_clock_style != 'modern'
  end

  def self.modern_clock?
    %w[modern both].include?(attendance_clock_style)
  end

  def self.item_allowed?(item, helper)
    return false if item[:expense] && (::Setting.plugin_redmine_wktime || {})['wktime_enable_expense_module'].to_s != '1'
    case item[:gate]
    when :attendance then helper.showAttendance
    when :shift_scheduling then helper.showShiftScheduling
    when :skill then helper.showSkill
    when :referrals then helper.isChecked('wktime_enable_referrals_module')
    when :device then helper.validateERPPermission('A_DEVICE')
    when :dashboard_admin then helper.validateERPPermission('ADM_ERP') || helper.validateERPPermission('A_EMP')
    when :hr_admin then helper.validateERPPermission('A_EMP')
    when :attendance_admin then helper.validateERPPermission('A_EMP') || helper.validateERPPermission('A_ATTEND')
    when :payroll_admin then helper.validateERPPermission('A_PAYRL')
    when :expense_admin then helper.validateERPPermission('A_EMP') || helper.validateERPPermission('M_BILL')
    when :comp_admin then helper.validateERPPermission('A_EMP') || helper.validateERPPermission('A_ATTEND') || helper.validateERPPermission('M_BILL')
    else true
    end
  end

  # Icon per wktime_menu item (the top layout's module strip), so the sidebar
  # shows the same entries with the same gating.
  MODULE_ICONS = {
    'wkdashboard' => 'layout',
    'wktime' => 'clock',
    'wkattendance' => 'people',
    'wklead' => 'briefcase',
    'wkinvoice' => 'receipt',
    'wkgltransaction' => 'banknote',
    'wkrfq' => 'file',
    'wkproduct' => 'file-stack',
    'wksurvey' => 'clipboard',
    'wkreport' => 'chart',
    'wkcrmenumeration' => 'sliders'
  }.freeze

  # The ERPmine module entries of wktime_menu, in the same order and with the
  # same permission/module gating the top layout's module strip renders.
  def self.module_items
    Redmine::MenuManager.items(:wktime_menu).children.filter_map do |item|
      next unless item.allowed?(User.current, nil)

      { :label => item.caption(nil), :path => item.url,
        :icon => MODULE_ICONS[item.name.to_s] || 'layout' }
    end
  end
end
