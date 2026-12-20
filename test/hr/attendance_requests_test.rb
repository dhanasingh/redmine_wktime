require_relative '../wktime_test_helper'

class AttendanceRequestsPagesTest < WktimePagesTestCase
  setup do
    ensure_builtin_groups
    @admin = sign_in(create_test_user('attreq_admin', true))
    @employee = create_test_user('attreq_emp', false, 'E-AR-1')
    @employee.parent_id = @admin.id
    @employee.save(:validate => false)
  end

  test 'my requests page renders the tabs and filters' do
    get '/wkattendance/requests'
    assert_response :success
    assert_includes response.body, 'Attendance requests'
    assert_includes response.body, 'My requests'
    assert_includes response.body, 'Team requests'
    ['att_req_status', 'att_req_kind', 'att_req_from', 'att_req_to'].each do |id|
      assert_includes response.body, id
    end
    assert_includes response.body, 'Waiting for approval'
  end

  test 'a correction appears under my requests' do
    sign_in(@employee)
    WkAttendanceCorrection.create!(:user_id => @employee.id, :work_on => Date.current,
                                   :reason => 'I attended work but forgot to clock in', :state => 'pending')
    get '/wkattendance/requests'
    assert_includes response.body, 'Attendance correction'
    assert_includes response.body, 'Add missing time'
    assert_includes response.body, 'Withdraw'
  end

  test 'a timesheet period can be submitted and listed' do
    sign_in(@employee)
    post '/wkattendance/periods/submit', :params => { :from => '2026-11-01', :to => '2026-11-30' }
    assert_response :redirect
    request = WkTimesheetRequest.where(:user_id => @employee.id).order(:id).last
    assert_not_nil request
    assert_equal 'pending', request.state
    get '/wkattendance/requests'
    assert_includes response.body, 'Timesheet'
    assert_includes response.body, 'Worked'
    assert_includes response.body, 'Expected'
  end

  test 'filters by kind and status' do
    sign_in(@employee)
    WkAttendanceCorrection.create!(:user_id => @employee.id, :work_on => Date.current, :reason => 'forgot', :state => 'approved')
    WkTimesheetRequest.create!(:user_id => @employee.id, :from_date => Date.current.beginning_of_month,
                               :to_date => Date.current.end_of_month, :state => 'pending', :requested_at => Time.current)
    get '/wkattendance/requests', :params => { :kind => 'timesheet' }
    assert_includes response.body, 'Timesheet'
    assert_not_includes response.body, 'Attendance correction</td>'
    get '/wkattendance/requests', :params => { :status => 'approved' }
    assert_includes response.body, 'Approved'
  end

  test 'a supervisor sees direct reports under team requests' do
    sign_in(@employee)
    WkTimesheetRequest.create!(:user_id => @employee.id, :from_date => Date.current.beginning_of_month,
                               :to_date => Date.current.end_of_month, :state => 'pending', :requested_at => Time.current)
    sign_in(@admin)
    get '/wkattendance/requests', :params => { :view => 'team' }
    assert_includes response.body, 'Team requests'
    assert_includes response.body, 'attreq_emp'.capitalize
  end

  test 'only a pending own request can be withdrawn' do
    sign_in(@employee)
    request = WkTimesheetRequest.create!(:user_id => @employee.id, :from_date => Date.current.beginning_of_month,
                                        :to_date => Date.current.end_of_month, :state => 'pending', :requested_at => Time.current)
    post "/wkattendance/requests/#{request.id}/withdraw", :params => { :kind => 'timesheet' }
    assert_response :redirect
    assert_equal 'withdrawn', request.reload.state
    other = WkTimesheetRequest.create!(:user_id => @admin.id, :from_date => Date.current.beginning_of_month,
                                       :to_date => Date.current.end_of_month, :state => 'pending', :requested_at => Time.current)
    post "/wkattendance/requests/#{other.id}/withdraw", :params => { :kind => 'timesheet' }
    assert_equal 'pending', other.reload.state
  end

  test 'the add attendance page carries the scraped fields' do
    sign_in(@admin)
    grant_erp_permission(@admin, 'A_ATTEND')
    get '/wkattendance/records/new', :params => { :employee_id => @employee.id }
    assert_response :success
    assert_includes response.body, 'Add attendance'
    ['record[work_on]', 'record[start]', 'record[end]', 'record[hours]', 'record[note]'].each do |field|
      assert_includes response.body, field
    end
    assert_includes response.body, 'An end before the start is the next day (night shift).'
  end

  test 'adding attendance stores the hours and note' do
    sign_in(@admin)
    grant_erp_permission(@admin, 'A_ATTEND')
    post '/wkattendance/records', :params => { :employee_id => @employee.id,
                                               :record => { :work_on => '2026-12-17', :start => '09:00',
                                                            :end => '17:30', :note => 'client site' } }
    assert_response :redirect
    record = WkAttendance.where(:user_id => @employee.id).order(:id).last
    assert_not_nil record
    assert_equal 8.5, record.hours
    assert_equal 'client site', record.note
  end

  test 'a night shift end before the start lands on the next day' do
    sign_in(@admin)
    grant_erp_permission(@admin, 'A_ATTEND')
    post '/wkattendance/records', :params => { :employee_id => @employee.id,
                                               :record => { :work_on => '2026-12-17', :start => '22:00', :end => '06:00' } }
    record = WkAttendance.where(:user_id => @employee.id).order(:id).last
    assert_equal 8.0, record.hours
    assert_equal record.start_time.to_date + 1, record.end_time.to_date
  end

  test 'hours alone are accepted when no times are given' do
    sign_in(@admin)
    grant_erp_permission(@admin, 'A_ATTEND')
    post '/wkattendance/records', :params => { :employee_id => @employee.id,
                                               :record => { :work_on => '2026-12-17', :hours => '7,5' } }
    record = WkAttendance.where(:user_id => @employee.id).order(:id).last
    assert_equal 7.5, record.hours
  end

  test 'an unreadable hours value is rejected' do
    sign_in(@admin)
    grant_erp_permission(@admin, 'A_ATTEND')
    post '/wkattendance/records', :params => { :employee_id => @employee.id,
                                               :record => { :work_on => '2026-12-17', :hours => 'seven' } }
    assert_response :redirect
    assert_nil WkAttendance.where(:user_id => @employee.id).order(:id).last
  end
end
