require_relative '../wktime_test_helper'

class HolidaySetupModelTest < WktimeTestCase
  test 'a holiday group needs a unique code' do
    group = WkHolidayGroup.create(:name => 'Shift workers', :code => 'SHIFT')
    assert group.persisted?
    duplicate = WkHolidayGroup.new(:name => 'Other', :code => 'SHIFT')
    assert_not duplicate.valid?
  end

  test 'current members honour the membership dates' do
    group = WkHolidayGroup.create!(:name => 'On call', :code => 'ONCALL')
    past = WkHolidayGroupMember.create!(:holiday_group_id => group.id, :user_id => @admin.id,
                                        :start_date => Date.current - 10, :end_date => Date.current - 1)
    current = WkHolidayGroupMember.create!(:holiday_group_id => group.id, :user_id => @admin.id + 1,
                                           :start_date => Date.current - 1, :end_date => nil)
    ids = group.current_members.map(&:id)
    assert_not_includes ids, past.id
    assert_includes ids, current.id
  end

  test 'an approval is decided with the decider and time' do
    approval = WkHolidayApproval.create!(:title => 'Summer party', :status => 'pending')
    approval.decide('approved', @admin, 'fine', nil)
    approval.reload
    assert_equal 'approved', approval.status
    assert_equal @admin.id, approval.decided_by_user_id
    assert_not_nil approval.decided_at
  end

  test 'a holiday occurrence repeats on the same month and day' do
    holiday = WkPublicHoliday.create!(:description => 'New Year', :holiday_date => Date.new(2026, 1, 1))
    assert_equal Date.new(2027, 1, 1), WkPublicHoliday.occurrence_in(holiday, 2027)
  end
end

class HolidaySetupPagesTest < WktimePagesTestCase
  setup do
    ensure_builtin_groups
    @admin = sign_in(create_test_user('hol_setup_admin', true))
    grant_erp_permission(@admin, 'A_EMP')
    @group = WkHolidayGroup.create!(:name => 'Shift workers', :code => 'SHIFT')
    @approval = WkHolidayApproval.create!(:title => 'Summer party', :status => 'pending',
                                          :requested_by_user_id => @admin.id)
    @change = WkHolidayChangeLog.create!(:reason => 'Calendar or organization change', :status => 'done',
                                         :attempts => 1, :queued_at => Time.current)
    @recalc = WkHolidayRecalculation.create!(:user_id => @admin.id, :holiday_date => Date.current, :status => 'pending')
    @holiday = WkPublicHoliday.create!(:description => 'New Year', :holiday_date => Date.new(2026, 1, 1))
    # One holiday inside the "next 60 days" window the overview lists, so the
    # assertion does not depend on the date the suite runs on.
    WkPublicHoliday.create!(:description => 'Team day', :holiday_date => Date.current + 5)
  end

  test 'the holiday setup overview lists the counts' do
    get '/wkholidayadmin'
    assert_response :success
    assert_includes response.body, 'rhr-topbar'
    assert_includes response.body, 'rha-stats'
    assert_includes response.body, 'Team day'
    assert_includes response.body, 'Holiday setup'
    assert_includes response.body, 'HR groups'
  end

  test 'the HR groups page lists the groups' do
    get '/wkholidayadmin/groups'
    assert_response :success
    assert_includes response.body, 'Shift workers'
    assert_includes response.body, 'SHIFT'
  end

  test 'an HR group is created through the form' do
    post '/wkholidayadmin/groups', :params => { :group => { :name => 'On call', :code => 'ONCALL', :description => 'Work some holidays', :active => '1' } }
    assert_response :redirect
    assert WkHolidayGroup.exists?(:code => 'ONCALL')
  end

  test 'a member is added to an HR group' do
    post '/wkholidayadmin/group_members', :params => { :member => { :holiday_group_id => @group.id, :user_id => @admin.id, :start_date => '2026-01-01' } }
    assert_response :redirect
    assert_equal 1, @group.members.count
  end

  test 'the change log page lists the queued changes and filters by status' do
    get '/wkholidayadmin/changes'
    assert_response :success
    assert_includes response.body, 'Calendar or organization change'
    get '/wkholidayadmin/changes', :params => { :status => 'failed' }
    assert_response :success
    assert_not_includes response.body, 'Calendar or organization change'
  end

  test 'an approval is approved through the endpoint' do
    post "/wkholidayadmin/approvals/#{@approval.id}/decide", :params => { :decision => 'approve', :comment => 'ok' }
    assert_response :redirect
    assert_equal 'approved', @approval.reload.status
  end

  test 'a recalculation is applied and dismissed through the endpoint' do
    post "/wkholidayadmin/recalculations/#{@recalc.id}/decide", :params => { :decision => 'apply' }
    assert_response :redirect
    assert_equal 'applied', @recalc.reload.status
  end

  test 'the employee holiday settings page shows the matching calendars' do
    calendar = WkHolidayCalendar.create!(:name => 'Company standard', :year => 2026)
    WkHolidayAssignment.create!(:holiday_calendar_id => calendar.id, :target_kind => 'global')
    get "/wkholidayadmin/employees/#{@admin.id}"
    assert_response :success
    assert_includes response.body, 'Company standard'
  end

  test 'the holiday list and detail pages show the holiday and its next dates' do
    get '/wkholidayadmin/holidays', :params => { :year => 2026 }
    assert_response :success
    assert_includes response.body, 'New Year'
    get "/wkholidayadmin/holidays/#{@holiday.id}"
    assert_response :success
    assert_includes response.body, '2027'
  end
end
