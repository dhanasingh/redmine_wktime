require_relative '../wktime_test_helper'

class InternalJobsPagesTest < WktimePagesTestCase
  setup do
    ensure_builtin_groups
    @reader = sign_in(create_test_user('job_reader'))
    @requisition = WkRecruitmentRequisition.create!(:title => 'Senior Backend Engineer', :reference => 'REQ-0101',
                                                    :status => 'open', :allow_internal_applications => true,
                                                    :allow_referrals => true)
    @hidden = WkRecruitmentRequisition.create!(:title => 'Account Executive', :reference => 'REQ-0102',
                                               :status => 'open', :allow_internal_applications => false)
  end

  test 'a plain employee sees the jobs on the board only' do
    get '/wkrecruitment/jobs'
    assert_response :success
    assert_includes response.body, 'rhr-topbar'
    assert_includes response.body, 'Senior Backend Engineer'
    assert_not_includes response.body, 'Account Executive'
  end

  test 'a recruiter sees the jobs not on the board and posts one' do
    recruiter = sign_in(create_test_user('job_recruiter', true))
    grant_erp_permission(recruiter, 'A_EMP')
    get '/wkrecruitment/jobs'
    assert_response :success
    assert_includes response.body, 'Account Executive'
    post "/wkrecruitment/jobs/#{@hidden.id}/post"
    assert_response :redirect
    assert @hidden.reload.allow_internal_applications
    get '/wkrecruitment/jobs'
    assert_includes response.body, 'Account Executive'
  end

  test 'applying for a job creates one application per candidate' do
    post "/wkrecruitment/jobs/#{@requisition.id}/apply"
    assert_response :redirect
    assert_equal 1, WkRecruitmentApplication.where(:requisition_id => @requisition.id).count
    post "/wkrecruitment/jobs/#{@requisition.id}/apply"
    assert_equal 1, WkRecruitmentApplication.where(:requisition_id => @requisition.id).count
  end

  test 'a job that is not on the board cannot be applied for' do
    post "/wkrecruitment/jobs/#{@hidden.id}/apply"
    assert_response :forbidden
  end
end
