require_relative '../wktime_test_helper'

class WkPolicyTest < WktimeTestCase
  test 'expense policy resolution respects scope, priority and dates' do
    employee = create_test_user('pol_emp')
    global = WkExpensePolicy.create!(:name => 'Global', :scope_kind => 'global', :priority => 5, :status => 'active')
    own = WkExpensePolicy.create!(:name => 'Own', :scope_kind => 'employee', :scope_id => employee.id, :priority => 1, :status => 'active')
    WkExpensePolicy.create!(:name => 'Expired', :scope_kind => 'employee', :scope_id => employee.id, :priority => 0,
                            :status => 'active', :effective_to => Date.current - 1)
    WkExpensePolicy.create!(:name => 'Inactive', :scope_kind => 'employee', :scope_id => employee.id, :priority => 0, :status => 'inactive')
    assert_equal own, WkExpensePolicy.resolve_for(employee)
    assert_equal global, WkExpensePolicy.resolve_for(create_test_user('other_emp'))
  end

  test 'duplicate claim is reported only when the policy blocks duplicates' do
    employee = create_test_user('dup_emp')
    policy = WkExpensePolicy.create!(:name => 'Dup', :scope_kind => 'global', :status => 'active', :block_duplicates => true)
    refute policy.duplicate_claim?(employee, 'Trip')
    WkExpenseReport.create!(:user_id => employee.id, :title => 'Trip', :total => 100, :status => 'draft')
    assert policy.duplicate_claim?(employee, 'Trip')
  end

  test 'attendance policy is resolved by employee location' do
    location = WkLocation.create!(:name => 'Loc A', :location_type_id => create_enum('LT', 'Office').id)
    employee = create_test_user('att_emp')
    employee.wk_user.update_column(:location_id, location.id)
    policy = WkAttendancePolicy.create!(:name => 'LocA', :grace_minutes => 10, :auto_close_hours => 9,
                                        :location_ids => location.id.to_s, :status => 'active')
    assert_equal policy, WkAttendancePolicy.resolve_for(employee)
  end

  test 'late minutes are measured from the scheduled shift start' do
    employee = create_test_user('late_emp')
    shift = WkShift.create!(:name => 'Day', :start_time => Time.zone.parse('2000-01-01 09:00'),
                            :end_time => Time.zone.parse('2000-01-01 17:00'))
    day = Date.new(2026, 12, 1)
    WkShiftSchedule.create!(:user_id => employee.id, :shift_id => shift.id, :schedule_date => day)
    late = Time.zone.local(2026, 12, 1, 9, 25)
    on_time = Time.zone.local(2026, 12, 1, 8, 55)
    assert_equal 25, WkAttendancePolicy.late_minutes(employee.id, day, late)
    assert_equal 0, WkAttendancePolicy.late_minutes(employee.id, day, on_time)
    assert_nil WkAttendancePolicy.late_minutes(employee.id, day + 1, late)
  end

  test 'open punches older than auto_close_hours are closed, recent ones are left alone' do
    employee = create_test_user('close_emp')
    WkAttendancePolicy.create!(:name => 'All', :auto_close_hours => 9, :status => 'active')
    old_punch = WkAttendance.create!(:user_id => employee.id, :start_time => Time.current - 12.hours, :hours => 0)
    recent_punch = WkAttendance.create!(:user_id => employee.id, :start_time => Time.current - 1.hour, :hours => 0)
    assert_equal 1, WkAttendancePolicy.close_stale_entries
    assert_not_nil old_punch.reload.end_time
    assert_in_delta 9.0, old_punch.hours.to_f, 0.001
    assert_nil recent_punch.reload.end_time
  end
end
