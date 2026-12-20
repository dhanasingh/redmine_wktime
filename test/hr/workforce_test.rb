require_relative '../wktime_test_helper'

class WkWorkforceTest < WktimeTestCase
  setup do
    @employee = create_test_user('wf_emp')
    @project = ensure_issue_fixtures
    @controller = WkworkforceController.new
  end

  def allocation(attributes = {})
    WkWorkforceAllocation.create!({ :project_id => @project.id, :employee_id => @employee.id,
                                    :start_on => Date.new(2026, 12, 1), :end_on => Date.new(2026, 12, 20),
                                    :allocation_percent => 50, :status => 'planned',
                                    :allocation_mode => 'percent' }.merge(attributes))
  end

  test 'overallocation is recorded above 100 percent plus the tolerance' do
    workforce_settings('wf_overallocation_tolerance' => 10)
    allocation(:allocation_percent => 105)
    assert_equal 0, @controller.send(:detect_overallocations, Date.new(2026, 12, 1), Date.new(2026, 12, 31))
    allocation(:allocation_percent => 10)
    assert_equal 1, @controller.send(:detect_overallocations, Date.new(2026, 12, 1), Date.new(2026, 12, 31))
  end

  test 'leave conflict is recorded when approved leave overlaps an allocation' do
    allocation
    issue = create_leave_type_issue('Annual leave')
    create_approved_leave(@employee, issue, Date.new(2026, 12, 10), Date.new(2026, 12, 11))
    assert_equal 1, @controller.send(:detect_leave_conflicts, Date.new(2026, 12, 1), Date.new(2026, 12, 31))
    conflict = WkWorkforceConflict.find_by(:kind => 'leave_conflict')
    assert_equal Date.new(2026, 12, 10), conflict.from_date
    assert_equal Date.new(2026, 12, 11), conflict.to_date
  end

  test 'milestone conflict is recorded inside the window below the minimum percent' do
    workforce_settings('wf_milestone_window_days' => 30, 'wf_milestone_min_percent' => 60)
    allocation
    assert_equal 1, @controller.send(:detect_milestones, Date.new(2026, 12, 1), Date.new(2026, 12, 31))
    assert_equal 'milestone', WkWorkforceConflict.last.kind
  end

  test 'low logged conflict is recorded below the low percent of planned hours' do
    workforce_settings('wf_low_logged_percent' => 80)
    allocation
    assert_equal 1, @controller.send(:detect_low_logged, Date.new(2026, 12, 1), Date.new(2026, 12, 31))
    assert_equal 'low_logged', WkWorkforceConflict.last.kind
  end

  test 'role match scores availability, position and skills' do
    position = create_enum('PS', 'Developer')
    @employee.wk_user.update_column(:position_id, position.id)
    skill_set = create_enum('SK', 'Ruby')
    WkSkill.create!(:user_id => @employee.id, :skill_set_id => skill_set.id, :rating => 4, :experience => 3)
    allocation
    @controller.instance_variable_set(:@from, Date.new(2026, 12, 1))
    @controller.instance_variable_set(:@to, Date.new(2026, 12, 31))
    @controller.instance_variable_set(:@role_id, position.id)
    row = @controller.send(:recommended_employees).detect { |r| r[:employee].id == @employee.id }
    assert_in_delta 50.0, row[:availability], 0.01
    assert row[:position_match]
    assert row[:has_skills]
    assert_in_delta 80.0, row[:score], 0.01  # 50 % * 40 + 40 + 20
  end

  test 'role match weights come from the workforce settings' do
    position = create_enum('PS', 'Developer')
    @employee.wk_user.update_column(:position_id, position.id)
    workforce_settings('wf_match_weight_availability' => 100, 'wf_match_weight_position' => 0, 'wf_match_weight_skills' => 0)
    @controller.instance_variable_set(:@from, Date.new(2026, 12, 1))
    @controller.instance_variable_set(:@to, Date.new(2026, 12, 31))
    @controller.instance_variable_set(:@role_id, position.id)
    row = @controller.send(:recommended_employees).detect { |r| r[:employee].id == @employee.id }
    assert_in_delta 100.0, row[:score], 0.01  # only availability counts, and it is 100 %
  end

  test 'unallocated employees are recorded as a conflict' do
    @controller.send(:detect_unallocated, Date.new(2026, 12, 1), Date.new(2026, 12, 31))
    conflict = WkWorkforceConflict.find_by(:employee_id => @employee.id, :kind => 'unallocated')
    assert_not_nil conflict
    assert_equal Date.new(2026, 12, 1), conflict.from_date
    # an allocation removes the conflict for that employee
    allocation
    @controller.send(:detect_unallocated, Date.new(2026, 12, 1), Date.new(2026, 12, 31))
    assert_equal 1, WkWorkforceConflict.where(:employee_id => @employee.id, :kind => 'unallocated').count
  end

  test 'hours above the weekly capacity are recorded as over_hours' do
    allocation(:allocation_mode => 'hours', :allocated_hours => 200, :allocation_percent => 0)
    assert_equal 1, @controller.send(:detect_over_hours, Date.new(2026, 12, 1), Date.new(2026, 12, 31))
    assert_equal 'over_hours', WkWorkforceConflict.last.kind
  end

  test 'planner bookings above the capacity are recorded as overbooked' do
    WkLeaveCalendar.create!(:name => 'Std 8h', :working_days => '1,2,3,4,5', :hours_per_day => 8, :active => true) unless WkLeaveCalendar.exists?(:name => 'Std 8h')
    WkPlannerCapacity.reset_cache!
    day = Date.new(2026, 12, 14)
    assert_equal 0, @controller.send(:detect_booking_conflicts, day, day)
    WkResourceBooking.create!(:user_id => @employee.id, :item_type => 'meeting', :title => 'Full day',
                              :start_at => Time.zone.local(2026, 12, 14, 9, 0),
                              :end_at => Time.zone.local(2026, 12, 14, 18, 0))
    assert_equal 1, @controller.send(:detect_booking_conflicts, day, day)
    conflict = WkWorkforceConflict.where(:employee_id => @employee.id, :kind => 'overbooked').last
    assert_not_nil conflict
    assert_equal 'warning', conflict.severity
    assert_includes conflict.note, '112.5'
  end

  test 'a booking inside the capacity records no overbooked conflict' do
    WkLeaveCalendar.create!(:name => 'Std 8h', :working_days => '1,2,3,4,5', :hours_per_day => 8, :active => true) unless WkLeaveCalendar.exists?(:name => 'Std 8h')
    WkPlannerCapacity.reset_cache!
    day = Date.new(2026, 12, 14)
    WkResourceBooking.create!(:user_id => @employee.id, :item_type => 'meeting', :title => 'Half day',
                              :start_at => Time.zone.local(2026, 12, 14, 9, 0),
                              :end_at => Time.zone.local(2026, 12, 14, 13, 0))
    assert_equal 0, @controller.send(:detect_booking_conflicts, day, day)
  end
end
