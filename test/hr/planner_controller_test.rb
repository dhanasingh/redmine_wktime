require_relative '../wktime_test_helper'

class WkPlannerControllerTest < WktimeTestCase
  setup do
    @controller = WkplannerController.new
  end

  test 'period covers one day, the monday-to-sunday week and the month' do
    wednesday = Date.new(2026, 12, 16)
    assert_equal [wednesday, wednesday], @controller.send(:period_for, 'day', wednesday)
    assert_equal [Date.new(2026, 12, 14), Date.new(2026, 12, 20)], @controller.send(:period_for, 'week', wednesday)
    assert_equal [Date.new(2026, 12, 1), Date.new(2026, 12, 31)], @controller.send(:period_for, 'month', wednesday)
  end

  test 'the week starts on monday even when the date is a sunday' do
    sunday = Date.new(2026, 12, 20)
    assert_equal Date.new(2026, 12, 14), @controller.send(:period_for, 'week', sunday).first
  end

  test 'navigation moves by the view step' do
    date = Date.new(2026, 12, 16)
    assert_equal Date.new(2026, 12, 17), @controller.send(:shift_date, 'day', date, 1)
    assert_equal Date.new(2026, 12, 23), @controller.send(:shift_date, 'week', date, 1)
    assert_equal Date.new(2026, 11, 16), @controller.send(:shift_date, 'month', date, -1)
  end

  test 'a booking takes its title from the issue when none is typed' do
    issue = create_leave_type_issue('Planner issue title')
    user = create_test_user('plan_book_user')
    booking = WkResourceBooking.new
    @controller.send(:apply_booking_attrs, booking,
                     { :item_type => 'issue', :title => '', :issue_id => issue.id,
                       :start_at => '2026-12-14T09:00', :end_at => '2026-12-14T10:00' }, user)
    assert_equal 'Planner issue title', booking.title
    assert_equal 'issue', booking.item_type
    assert_equal user.id, booking.user_id
    assert_equal Time.zone.local(2026, 12, 14, 9, 0), booking.start_at
    assert_equal Time.zone.local(2026, 12, 14, 10, 0), booking.end_at
  end

  test 'an unknown item type falls back to meeting' do
    user = create_test_user('plan_book_user2')
    booking = WkResourceBooking.new
    @controller.send(:apply_booking_attrs, booking,
                     { :item_type => 'nonsense', :title => 'Something',
                       :start_at => '2026-12-14T09:00', :end_at => '2026-12-14T10:00' }, user)
    assert_equal 'meeting', booking.item_type
  end

  test 'a chip carries the time range only for time based entries' do
    entry = WkPlannerCapacity::Entries.new(:key => 'booking:1', :item_type => 'meeting', :title => 'Standup',
                                           :user_id => @admin.id, :source => 'booking', :reference_id => 1,
                                           :start_at => Time.zone.local(2026, 12, 14, 9, 0),
                                           :end_at => Time.zone.local(2026, 12, 14, 10, 30), :extra => {})
    chip = @controller.send(:chip_for, entry, Date.new(2026, 12, 14))
    assert_equal '09:00–10:30', chip[:time]
    assert_equal 1, chip[:booking_id]

    allocation = WkPlannerCapacity::Entries.new(:key => 'allocation:2', :item_type => 'allocation', :title => 'Project',
                                                :user_id => @admin.id, :source => 'allocation', :reference_id => 2,
                                                :start_at => Date.new(2026, 12, 1).beginning_of_day,
                                                :end_at => Date.new(2026, 12, 31).end_of_day, :extra => {})
    assert_nil @controller.send(:chip_for, allocation, Date.new(2026, 12, 14))[:time]
  end

  test 'the resource planner permission label is translated' do
    perm = WkPermission.find_or_create_by!(:short_name => 'A_PLANNER') do |row|
      row.name = 'ADMIN RESOURCE PLANNER PRIVILEGE'
      row.modules = 'HR'
    end
    assert_equal 'Admin Resource Planner Privilege', I18n.t(perm.name)
  end
end
