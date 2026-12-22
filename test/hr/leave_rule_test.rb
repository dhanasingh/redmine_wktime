require_relative '../wktime_test_helper'

class WkLeaveRuleTest < WktimeTestCase
  test 'half-day request counts half a day' do
    request = WkLeaveReq.new(:start_date => Date.new(2026, 6, 1), :end_date => Date.new(2026, 6, 1), :half_day => true)
    assert_equal 0.5, WkLeaveRule.request_days(request)
  end

  test 'weekend days are not counted' do
    user = create_test_user('rule_emp')
    # 2026-06-06 is a Saturday, 2026-06-07 Sunday, 2026-06-08 Monday
    days = WkLeaveRule.count_days(user.id, Date.new(2026, 6, 6), Date.new(2026, 6, 8), false)
    assert_equal 1, days
  end

  test 'employee working week overrides the location calendar' do
    user = create_test_user('rule_emp2')
    sun_thu = WkLeaveCalendar.create!(:name => 'Sun-Thu', :working_days => '7,1,2,3,4', :active => true)
    WkEmployeeWorkCalendar.create!(:user_id => user.id, :leave_calendar_id => sun_thu.id, :effective_from => Date.new(2026, 1, 1))
    assert_equal [7, 1, 2, 3, 4], WkLeaveRule.working_days_for(user.id, Date.new(2026, 6, 1))
  end

  test 'optional holiday counts only when the employee selected it' do
    user = create_test_user('rule_emp3')
    holiday = WkPublicHoliday.create!(:holiday_date => Date.new(2026, 3, 20), :description => 'Optional day', :is_optional => true)
    assert_empty WkLeaveRule.public_holiday_dates(user.id, Date.new(2026, 3, 1), Date.new(2026, 3, 31))
    WkHolidaySelection.create!(:user_id => user.id, :holiday_id => holiday.id, :year => 2026, :state => 'selected')
    assert_includes WkLeaveRule.public_holiday_dates(user.id, Date.new(2026, 3, 1), Date.new(2026, 3, 31)), Date.new(2026, 3, 20)
  end

  test 'override adds a holiday and removes a calendar holiday' do
    user = create_test_user('rule_emp4')
    WkPublicHoliday.create!(:holiday_date => Date.new(2026, 5, 1), :description => 'Labour day')
    WkHolidayOverride.create!(:user_id => user.id, :override_date => Date.new(2026, 4, 2), :state => 'holiday')
    WkHolidayOverride.create!(:user_id => user.id, :override_date => Date.new(2026, 5, 1), :state => 'workday')
    april = WkLeaveRule.public_holiday_dates(user.id, Date.new(2026, 4, 1), Date.new(2026, 4, 30))
    may = WkLeaveRule.public_holiday_dates(user.id, Date.new(2026, 5, 1), Date.new(2026, 5, 31))
    assert_includes april, Date.new(2026, 4, 2)
    refute_includes may, Date.new(2026, 5, 1)
  end

  test 'holiday calendar assignment brings the calendar location holidays' do
    user = create_test_user('rule_emp5')
    location = WkLocation.create!(:name => 'Loc B', :location_type_id => create_enum('LT', 'Office').id)
    WkPublicHoliday.create!(:holiday_date => Date.new(2026, 8, 15), :description => 'Loc B day', :location_id => location.id)
    calendar = WkHolidayCalendar.create!(:name => 'Loc B 2026', :year => 2026, :location_ids => location.id.to_s, :active => true)
    WkHolidayAssignment.create!(:holiday_calendar_id => calendar.id, :target_kind => 'employee', :target_id => user.id)
    dates = WkLeaveRule.public_holiday_dates(user.id, Date.new(2026, 8, 1), Date.new(2026, 8, 31))
    assert_includes dates, Date.new(2026, 8, 15)
  end

  test 'the leave type colour column sets the chip band and the name is only the fallback' do
    ensure_issue_fixtures
    issue = create_leave_type_issue('Sick leave')
    setting = WkLeaveTypeSetting.find_by(:issue_id => issue.id)
    setting.update(:color => 'teal')
    helper = Object.new.extend(WkleaverequestHelper)
    assert_equal 'teal', helper.wk_leave_type_band('Sick leave', issue.id)

    setting.update(:color => nil)
    fresh = Object.new.extend(WkleaverequestHelper)
    assert_equal 'red', fresh.wk_leave_type_band('Sick leave', issue.id)
  end

  test 'a stored colour outside the stylesheet bands is not drawn' do
    ensure_issue_fixtures
    issue = create_leave_type_issue('Band leave')
    WkLeaveTypeSetting.find_by(:issue_id => issue.id).update_column(:color, 'purple')
    helper = Object.new.extend(WkleaverequestHelper)
    assert_not_equal 'purple', helper.wk_leave_type_band('Band leave', issue.id)
  end

  test 'a request shorter than the notice period is rejected' do
    ensure_issue_fixtures
    issue = create_leave_type_issue('Notice leave')
    setting = WkLeaveTypeSetting.find_by(:issue_id => issue.id)
    setting.update(:min_notice_days => 5, :tracks_balance => false)
    request = WkLeaveReq.new(:user_id => @admin.id, :leave_type_id => issue.id,
                             :start_date => Date.current + 1, :end_date => Date.current + 1)
    assert_includes WkLeaveRule.violations(request).join(' '), 'notice'
  end
end
