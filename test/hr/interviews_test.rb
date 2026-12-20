require_relative '../wktime_test_helper'

class InterviewsTest < WktimePagesTestCase
  setup do
    ensure_builtin_groups
    @admin = sign_in(create_test_user('interview_admin', true))
    grant_erp_permission(@admin, 'A_EMP')
    @requisition = WkRecruitmentRequisition.create!(:title => 'Senior Backend Engineer', :reference => 'REQ-0201',
                                                    :status => 'open')
    @candidate = WkRecruitmentCandidate.create!(:first_name => 'Alex', :last_name => 'Morgan',
                                                :email => 'alex@example.com')
    @application = WkRecruitmentApplication.create!(:requisition_id => @requisition.id, :candidate_id => @candidate.id,
                                                    :status => 'active', :applied_on => Date.current)
  end

  test 'an interview is scheduled on the interview page and listed' do
    get '/wkrecruitment/interviews'
    assert_response :success
    assert_includes response.body, 'Schedule an interview'
    post '/wkrecruitment/interviews', :params => { :interview => {
      :application_id => @application.id, :scheduled_at => (Time.current + 1.day).strftime('%Y-%m-%dT%H:%M'),
      :duration_minutes => 45, :mode => 'video', :location => 'https://meet.example.com/abc',
      :interviewer => 'Sam Tester', :status => 'scheduled', :notes => 'Technical round'
    } }
    assert_response :redirect
    interview = WkRecruitmentInterview.where(:application_id => @application.id).first
    assert_not_nil interview
    assert_equal 45, interview.duration_minutes
    assert_equal 'video', interview.mode
    get '/wkrecruitment/interviews'
    assert_response :success
    assert_includes response.body, 'Alex Morgan'
    assert_includes response.body, 'Senior Backend Engineer'
    assert_includes response.body, 'Sam Tester'
  end

  test 'an interview without a date is refused' do
    post '/wkrecruitment/interviews', :params => { :interview => { :application_id => @application.id,
                                                                   :scheduled_at => '' } }
    assert_response :redirect
    assert_equal 0, WkRecruitmentInterview.count
  end

  test 'deleting an interview removes it' do
    interview = WkRecruitmentInterview.create!(:application_id => @application.id,
                                               :scheduled_at => Time.current + 2.days, :status => 'scheduled')
    post "/wkrecruitment/interviews/#{interview.id}/delete"
    assert_response :redirect
    assert_nil WkRecruitmentInterview.find_by(:id => interview.id)
  end

  test 'only a recruiter manages interviews' do
    plain = sign_in(create_test_user('interview_plain'))
    get '/wkrecruitment/interviews'
    assert_response :forbidden
    grant_erp_permission(plain, 'A_ATTEND')
    get '/wkrecruitment/interviews'
    assert_response :success
    post '/wkrecruitment/interviews', :params => { :interview => {
      :application_id => @application.id, :scheduled_at => (Time.current + 1.day).strftime('%Y-%m-%dT%H:%M') } }
    assert_response :forbidden
  end

  # The dashboard card reads the interviews table, not the applications that
  # happen to sit in an interview stage.
  test 'the upcoming interviews card shows scheduled interviews ahead of now' do
    WkRecruitmentInterview.create!(:application_id => @application.id, :scheduled_at => Time.current + 1.day,
                                   :status => 'scheduled', :interviewer => 'Sam Tester')
    WkRecruitmentInterview.create!(:application_id => @application.id, :scheduled_at => Time.current - 3.days,
                                   :status => 'scheduled')
    WkRecruitmentInterview.create!(:application_id => @application.id, :scheduled_at => Time.current + 2.days,
                                   :status => 'cancelled')
    metrics = WkDashboardMetrics.new(:from => Date.current - 30, :to => Date.current)
    rows = metrics.recruitment_interview_rows
    assert_equal 1, rows.size
    assert_equal 'Alex Morgan', rows.first[:candidate]
    assert_equal 'Senior Backend Engineer', rows.first[:requisition]
    get '/wkdashboard/recruitment'
    assert_response :success
    assert_includes response.body, 'Alex Morgan'
  end

  # The expiring contracts card reads the contract end date.
  test 'the expiring contracts card reads the contract end date, not the termination date' do
    contracting = create_test_user('contract_emp', false)
    wk = WkUser.find_by(:user_id => contracting.id)
    wk.contract_end_date = Date.current + 20
    wk.termination_date = Date.current + 200
    wk.save(:validate => false)
    rows = WkDashboardMetrics.new(:from => Date.current - 30, :to => Date.current).expiring_contract_rows
    assert_equal 1, rows.size
    assert_equal contracting.name, rows.first[:employee]
    assert_equal Date.current + 20, rows.first[:date]
  end
end
