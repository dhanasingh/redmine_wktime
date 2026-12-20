require_relative '../wktime_test_helper'

class WkPlannerCapacityTest < WktimeTestCase
  MON = Date.new(2026, 12, 14)
  TUE = Date.new(2026, 12, 15)
  WED = Date.new(2026, 12, 16)
  THU = Date.new(2026, 12, 17)
  FRI = Date.new(2026, 12, 18)
  SAT = Date.new(2026, 12, 19)

  setup do
    WkLeaveCalendar.create!(:name => 'Std 8h', :working_days => '1,2,3,4,5', :hours_per_day => 8, :active => true) unless WkLeaveCalendar.exists?(:name => 'Std 8h')
    @project = ensure_issue_fixtures
    @employee = create_test_user('plan_emp1', false, 'P1001')
    @colleague = create_test_user('plan_emp2', false, 'P1002')
    WkPlannerCapacity.reset_cache!
  end

  # Two bookings that together push a Monday over its 8 h capacity.
  def overbook_monday
    book(@employee, 'Morning block', MON, 9, 14)   # 5 h
    book(@employee, 'Afternoon block', MON, 14, 18) # 4 h
  end

  def book(user, title, date, from_hour, to_hour, type = 'meeting')
    WkResourceBooking.create!(:user_id => user.id, :item_type => type, :title => title,
                              :start_at => Time.zone.local(date.year, date.month, date.day, from_hour, 0),
                              :end_at => Time.zone.local(date.year, date.month, date.day, to_hour, 0))
  end

  # ---------- day capacity ----------

  test 'a weekday gives the calendar hours times the fte' do
    assert_in_delta 8.0, WkPlannerCapacity.day_capacity(@employee.id, MON), 0.01
    @employee.wk_user.update_column(:fte, 0.5)
    WkPlannerCapacity.reset_cache!
    assert_in_delta 4.0, WkPlannerCapacity.day_capacity(@employee.id, MON), 0.01
  end

  test 'a weekend and a public holiday have no capacity' do
    assert_equal 0.0, WkPlannerCapacity.day_capacity(@employee.id, SAT)
    WkPublicHoliday.create!(:holiday_date => TUE, :description => 'Public holiday')
    assert_equal 0.0, WkPlannerCapacity.day_capacity(@employee.id, TUE)
  end

  test 'an employee working week overrides the calendar hours' do
    sun_thu = WkLeaveCalendar.create!(:name => 'Sun-Thu 6h', :working_days => '7,1,2,3,4', :hours_per_day => 6, :active => true)
    WkEmployeeWorkCalendar.create!(:user_id => @employee.id, :leave_calendar_id => sun_thu.id, :effective_from => Date.new(2026, 1, 1))
    WkPlannerCapacity.reset_cache!
    assert_in_delta 6.0, WkPlannerCapacity.day_capacity(@employee.id, MON), 0.01
    assert_equal 0.0, WkPlannerCapacity.day_capacity(@employee.id, FRI)
  end

  # ---------- booking entries and hours ----------

  test 'a manual booking books its own duration' do
    book(@employee, 'Sprint planning', MON, 9, 10)
    list = WkPlannerCapacity.entries(MON, MON, :user_id => @employee.id)
    assert_equal 1, list.size
    assert_equal 'meeting', list.first.item_type
    assert_in_delta 1.0, WkPlannerCapacity.booked_hours(@employee.id, MON, list), 0.01
  end

  test 'a booking that crosses midnight books each day separately' do
    WkResourceBooking.create!(:user_id => @employee.id, :item_type => 'meeting', :title => 'Night shift',
                              :start_at => Time.zone.local(2026, 12, 14, 22, 0), :end_at => Time.zone.local(2026, 12, 15, 2, 0))
    list = WkPlannerCapacity.entries(MON, TUE, :user_id => @employee.id)
    assert_in_delta 2.0, WkPlannerCapacity.hours_on(list.first, MON), 0.01
    assert_in_delta 2.0, WkPlannerCapacity.hours_on(list.first, TUE), 0.01
  end

  test 'a booking ending before it starts is invalid' do
    booking = WkResourceBooking.new(:user_id => @employee.id, :item_type => 'meeting', :title => 'Bad',
                                    :start_at => Time.zone.local(2026, 12, 14, 10, 0), :end_at => Time.zone.local(2026, 12, 14, 9, 0))
    refute booking.valid?
    assert booking.errors[:end_at].any?
  end

  test 'approved leave books the whole day and a half day books half' do
    issue = create_leave_type_issue('Planner annual leave')
    create_approved_leave(@employee, issue, WED, WED)
    list = WkPlannerCapacity.entries(WED, WED, :user_id => @employee.id)
    assert_in_delta 8.0, WkPlannerCapacity.booked_hours(@employee.id, WED, list), 0.01
    request = WkLeaveReq.where(:user_id => @employee.id).last
    request.update_column(:half_day, true)
    list = WkPlannerCapacity.entries(WED, WED, :user_id => @employee.id)
    assert_in_delta 4.0, WkPlannerCapacity.booked_hours(@employee.id, WED, list), 0.01
  end

  test 'unapproved leave is not booked' do
    issue = create_leave_type_issue('Planner pending leave')
    request = WkLeaveReq.new(:user_id => @employee.id, :leave_type_id => issue.id, :start_date => WED, :end_date => WED)
    request.save(:validate => false)
    assert_empty WkPlannerCapacity.entries(WED, WED, :user_id => @employee.id).select { |e| e.item_type == 'leave' }
  end

  test 'a project allocation books its percent of the day capacity' do
    WkWorkforceAllocation.create!(:project_id => @project.id, :employee_id => @employee.id,
                                  :start_on => Date.new(2026, 12, 1), :end_on => Date.new(2026, 12, 31),
                                  :allocation_percent => 50, :status => 'planned', :allocation_mode => 'percent')
    assert_in_delta 4.0, WkPlannerCapacity.booked_hours(@employee.id, THU), 0.01
  end

  test 'an allocation in hours mode spreads its hours over the working days' do
    WkWorkforceAllocation.create!(:project_id => @project.id, :employee_id => @employee.id,
                                  :start_on => MON, :end_on => FRI, :allocated_hours => 20,
                                  :status => 'planned', :allocation_mode => 'hours')
    assert_in_delta 4.0, WkPlannerCapacity.booked_hours(@employee.id, THU), 0.01
  end

  test 'a training session books the attendees time' do
    course = WkTraining.create!(:name => 'Planner course', :active => true)
    session_row = WkTrainingSession.create!(:training_id => course.id, :starts_at => Time.zone.local(2026, 12, 18, 9, 0),
                                            :ends_at => Time.zone.local(2026, 12, 18, 12, 0), :status => 'scheduled')
    WkTrainingSessionAttendee.create!(:session_id => session_row.id, :user_id => @employee.id, :status => 'attended')
    assert_in_delta 3.0, WkPlannerCapacity.booked_hours(@employee.id, FRI), 0.01
  end

  test 'a holiday entry carries no hours and closes the day' do
    WkPublicHoliday.create!(:holiday_date => TUE, :description => 'Public holiday')
    list = WkPlannerCapacity.entries(TUE, TUE, :user_id => @employee.id)
    holiday = list.detect { |e| e.item_type == 'holiday' }
    assert_not_nil holiday
    assert_equal 0.0, WkPlannerCapacity.hours_on(holiday, TUE)
    assert_equal 0.0, WkPlannerCapacity.day_capacity(@employee.id, TUE)
  end

  # ---------- bands and capacity rows ----------

  test 'workload bands follow the documented thresholds' do
    assert_equal 'free', WkPlannerCapacity.band(0)
    assert_equal 'free', WkPlannerCapacity.band(25)
    assert_equal 'light', WkPlannerCapacity.band(26)
    assert_equal 'busy', WkPlannerCapacity.band(60)
    assert_equal 'full', WkPlannerCapacity.band(100)
    assert_equal 'overbooked', WkPlannerCapacity.band(100.1)
    assert_equal 'off', WkPlannerCapacity.band(nil)
  end

  test 'capacity row reports overtime, idle and shortage days' do
    book(@employee, 'Morning', MON, 9, 13)
    book(@employee, 'Afternoon', MON, 13, 19) # 10 h on an 8 h day
    book(@employee, 'Short', THU, 9, 12)      # 3 h on an 8 h day
    row = WkPlannerCapacity.capacity_row(@employee.id, MON, THU)
    assert_in_delta 32.0, row[:available], 0.01
    assert_in_delta 13.0, row[:planned], 0.01
    assert_in_delta 19.0, row[:remaining], 0.01
    assert_in_delta 2.0, row[:overtime], 0.01
    assert_in_delta 21.0, row[:idle], 0.01
    assert_equal 1, row[:shortage_days]
  end

  test 'summary and interval summary aggregate the employees in scope' do
    book(@employee, 'Morning', MON, 8, 12)
    summary = WkPlannerCapacity.summary(MON, FRI, :user_ids => [@employee.id, @colleague.id])
    assert_equal 2, summary[:users]
    assert_in_delta 80.0, summary[:available], 0.01
    assert_in_delta 4.0, summary[:planned], 0.01
    assert_in_delta 5.0, summary[:utilization], 0.1
    interval = WkPlannerCapacity.interval_summary(MON, 30, :user_ids => [@employee.id])
    assert_equal 30, interval[:days]
    assert_equal MON + 29, interval[:to]
    assert interval[:available] > 0
  end

  test 'monthly percent returns one column per requested month' do
    book(@employee, 'Morning', MON, 8, 12)
    result = WkPlannerCapacity.monthly_percent([[2026, 12], [2027, 1]], :user_id => @employee.id)
    assert_equal 2, result[@employee.id].size
    assert_equal 'Dec 2026', result[@employee.id].first[:label]
    assert_in_delta 4.0, result[@employee.id].first[:planned], 0.01
  end

  # ---------- filters ----------

  test 'entries can be filtered by item type, project and search text' do
    WkResourceBooking.create!(:user_id => @employee.id, :item_type => 'meeting', :title => 'Sprint review',
                              :project_id => @project.id, :start_at => Time.zone.local(2026, 12, 14, 9, 0),
                              :end_at => Time.zone.local(2026, 12, 14, 10, 0))
    book(@employee, 'Support call', MON, 11, 12, 'support')
    assert_equal 1, WkPlannerCapacity.entries(MON, MON, :user_id => @employee.id, :item_type => 'support').size
    assert_equal 1, WkPlannerCapacity.entries(MON, MON, :user_id => @employee.id, :project_id => @project.id).size
    assert_equal 1, WkPlannerCapacity.entries(MON, MON, :user_id => @employee.id, :q => 'review').size
  end

  # ---------- conflicts ----------

  test 'an overlapping booking is reported as a conflict' do
    book(@employee, 'Existing', MON, 9, 12)
    candidate = WkResourceBooking.new(:user_id => @employee.id, :item_type => 'meeting', :title => 'Clash',
                                      :start_at => Time.zone.local(2026, 12, 14, 11, 0), :end_at => Time.zone.local(2026, 12, 14, 13, 0))
    conflicts = WkPlannerCapacity.conflicts_for(candidate)
    assert conflicts.any? { |c| c[:kind] == 'overlap' && c[:title] == 'Existing' }
  end

  test 'a booking that pushes a day over capacity is reported' do
    book(@employee, 'Most of the day', MON, 9, 17)
    candidate = WkResourceBooking.new(:user_id => @employee.id, :item_type => 'meeting', :title => 'Extra',
                                      :start_at => Time.zone.local(2026, 12, 14, 17, 0), :end_at => Time.zone.local(2026, 12, 14, 19, 0))
    conflicts = WkPlannerCapacity.conflicts_for(candidate)
    assert conflicts.any? { |c| c[:kind] == 'over_capacity' }
  end

  # ---------- balancing ----------

  test 'an overbooked day suggests moving the booking to a free colleague' do
    overbook_monday
    suggestions = WkPlannerCapacity.balancing_suggestions(MON, MON, :user_ids => [@employee.id, @colleague.id])
    reassign = suggestions.detect { |s| s[:kind] == 'reassign' }
    assert_not_nil reassign
    assert_equal @colleague.id, reassign[:to_user_id]
    assert_in_delta 5.0, reassign[:hours], 0.01
  end

  test 'when nobody has room the booking is delayed to the next free day' do
    overbook_monday
    suggestions = WkPlannerCapacity.balancing_suggestions(MON, MON, :user_id => @employee.id)
    delay = suggestions.detect { |s| s[:kind] == 'delay' }
    assert_not_nil delay
    assert_equal MON + 1, delay[:to_date]
    assert_in_delta 5.0, delay[:hours], 0.01
  end

  # ---------- dashboard aggregations ----------

  test 'the weekly trend gives the utilisation of each monday to sunday week' do
    book(@employee, 'Monday work', MON, 9, 17)
    trend = WkPlannerCapacity.weekly_trend(MON, FRI, :user_id => @employee.id)
    assert_equal 1, trend.size
    assert_equal MON, trend.first[:start]
    assert_in_delta 40.0, trend.first[:available], 0.01
    assert_in_delta 8.0, trend.first[:planned], 0.01
    assert_in_delta 20.0, trend.first[:utilization], 0.01
  end

  test 'the weekly trend splits a range over two weeks' do
    trend = WkPlannerCapacity.weekly_trend(MON, MON + 7, :user_id => @employee.id)
    assert_equal [MON, MON + 7], trend.map { |w| w[:start] }
  end

  test 'a week clipped by the range is labelled with its real first and last day' do
    # range starts on a wednesday and ends on a friday: the bucket is wed 16 .. fri 18
    trend = WkPlannerCapacity.weekly_trend(WED, FRI, :user_id => @employee.id)
    assert_equal 1, trend.size
    assert_equal WED, trend.first[:start]
    assert_equal FRI, trend.first[:end]
    assert_equal "Dec 16–Dec 18", trend.first[:label]
  end

  test 'a whole monday to sunday week is labelled with its monday' do
    trend = WkPlannerCapacity.weekly_trend(MON, MON + 6, :user_id => @employee.id)
    assert_equal 'Dec 14', trend.first[:label]
  end

  test 'the weekly trend still counts the booked hours of a clipped week' do
    book(@employee, 'Wednesday work', WED, 9, 13)
    trend = WkPlannerCapacity.weekly_trend(WED, FRI, :user_id => @employee.id)
    assert_in_delta 4.0, trend.first[:planned], 0.01
    assert_in_delta 24.0, trend.first[:available], 0.01
  end

  test 'project allocation sums the hours booked on each project' do
    WkResourceBooking.create!(:user_id => @employee.id, :item_type => 'issue', :title => 'Build',
                              :project_id => @project.id, :start_at => Time.zone.local(2026, 12, 14, 9, 0),
                              :end_at => Time.zone.local(2026, 12, 14, 12, 0))
    rows = WkPlannerCapacity.project_allocation(MON, FRI, :user_id => @employee.id)
    assert_equal 1, rows.size
    assert_equal @project.name, rows.first[:name]
    assert_in_delta 3.0, rows.first[:hours], 0.01
  end

  test 'upcoming leave lists the approved leave of the range' do
    leave_issue = create_leave_type_issue('Planner annual leave')
    create_approved_leave(@employee, leave_issue, TUE, WED)
    rows = WkPlannerCapacity.upcoming_leave(MON, FRI, :user_id => @employee.id)
    assert_equal 1, rows.size
    assert_equal @employee.id, rows.first[:user_id]
    assert_equal TUE, rows.first[:from]
    assert_equal WED, rows.first[:to]
    assert_equal 'Planner annual leave', rows.first[:title]
  end

  test 'overbooked resources lists employees above eighty percent, worst first' do
    overbook_monday
    rows = WkPlannerCapacity.overbooked_resources(MON, MON, :user_ids => [@employee.id, @colleague.id])
    assert_equal 1, rows.size
    row = rows.first
    assert_equal @employee.id, row[:user_id]
    assert row[:overbooked]
    assert_equal 1, row[:shortage_days]
    assert_in_delta 112.5, row[:utilization], 0.1
  end

  test 'unassigned capacity lists employees with hours left, most first' do
    book(@colleague, 'Half day', MON, 9, 13)
    rows = WkPlannerCapacity.unassigned_capacity(MON, MON, :user_ids => [@employee.id, @colleague.id])
    assert_equal [@employee.id, @colleague.id], rows.map { |r| r[:user_id] }
    assert_in_delta 8.0, rows.first[:remaining], 0.01
    assert_in_delta 4.0, rows.last[:remaining], 0.01
  end

  test 'the booking summary counts entries and hours per type' do
    book(@employee, 'Review', MON, 9, 11)
    book(@employee, 'Support call', MON, 11, 12, 'support')
    rows = WkPlannerCapacity.booking_summary(MON, MON, :user_id => @employee.id)
    by_type = rows.map { |r| [r[:item_type], r] }.to_h
    assert_equal 1, by_type['meeting'][:count]
    assert_in_delta 2.0, by_type['meeting'][:hours], 0.01
    assert_equal 1, by_type['support'][:count]
    assert_in_delta 1.0, by_type['support'][:hours], 0.01
  end

  test 'the expiring allocation lookahead comes from the workforce settings' do
    WkWorkforceAllocation.create!(:project_id => @project.id, :employee_id => @employee.id,
                                  :start_on => MON, :end_on => WED + 60, :allocation_mode => 'percent',
                                  :allocation_percent => 50, :status => 'confirmed')
    assert_empty WkPlannerCapacity.expiring_allocations(FRI, FRI, :user_id => @employee.id)
    workforce_settings('wf_expiring_allocation_days' => 90)
    rows = WkPlannerCapacity.expiring_allocations(FRI, FRI, :user_id => @employee.id)
    assert_equal 1, rows.size
    assert_equal WED + 60, rows.first[:end_on]
  end

  test 'expiring allocations lists the allocations ending within thirty days after the range' do
    WkWorkforceAllocation.create!(:project_id => @project.id, :employee_id => @employee.id,
                                  :start_on => MON, :end_on => WED + 30, :allocation_mode => 'percent',
                                  :allocation_percent => 50, :status => 'confirmed', :role_name => 'Dev')
    WkWorkforceAllocation.create!(:project_id => @project.id, :employee_id => @employee.id,
                                  :start_on => MON, :end_on => WED + 90, :allocation_mode => 'percent',
                                  :allocation_percent => 50, :status => 'confirmed')
    rows = WkPlannerCapacity.expiring_allocations(FRI, FRI, :user_id => @employee.id)
    assert_equal 1, rows.size
    assert_equal WED + 30, rows.first[:end_on]
    assert_equal 28, rows.first[:days_left]
    assert_equal @project.name, rows.first[:project]
  end

  test 'the heatmap gives a band per employee and day' do
    overbook_monday
    heat = WkPlannerCapacity.heatmap(MON, TUE, :user_id => @employee.id)
    cells = heat[@employee.id]
    assert_equal [MON, TUE], cells.map { |c| c[:date] }
    assert_equal 'overbooked', cells.first[:band]
    assert_in_delta 112.5, cells.first[:utilization], 0.1
    assert_equal 'free', cells.last[:band]
  end

  # ---------- dashboard widgets ----------

  test 'default widgets apply until the user saves a selection' do
    assert_equal WkPlannerDashboardWidget::DEFAULT_KEYS, WkPlannerDashboardWidget.for_user(@employee.id)
    WkPlannerDashboardWidget.replace_for(@employee.id, %w[team_capacity booking_summary not_a_widget])
    assert_equal %w[team_capacity booking_summary], WkPlannerDashboardWidget.for_user(@employee.id)
  end

  test 'an unknown widget key is rejected by the model' do
    widget = WkPlannerDashboardWidget.new(:user_id => @employee.id, :widget_key => 'nonsense')
    refute widget.valid?
  end
end
