require_relative '../wktime_test_helper'

# The recruitment POST actions of the application page: stage move, rejection,
# withdrawal, interview, offer creation and the offer workflow.
class RecruitmentActionsTest < WktimePagesTestCase
  setup do
    ensure_builtin_groups
    @admin = sign_in(create_test_user('recact_admin', true))
    grant_erp_permission(@admin, 'A_EMP')
    @requisition = WkRecruitmentRequisition.create!(:title => 'Platform Engineer', :reference => 'REQ-0301',
                                                    :status => 'open')
    @candidate = WkRecruitmentCandidate.create!(:first_name => 'Nina', :last_name => 'Klein',
                                                :email => 'nina@example.com')
    @stage_screen = WkRecruitmentStage.create!(:name => 'Screening', :sort_order => 1, :stage_kind => 'screening')
    @stage_offer = WkRecruitmentStage.create!(:name => 'Offer', :sort_order => 2, :stage_kind => 'offer')
    @application = WkRecruitmentApplication.create!(:requisition_id => @requisition.id, :candidate_id => @candidate.id,
                                                    :status => 'active', :applied_on => Date.current,
                                                    :stage_id => @stage_screen.id)
  end

  test 'the stage move changes the stage of the application' do
    post "/wkrecruitment/applications/#{@application.id}/move", :params => { :stage_id => @stage_offer.id,
                                                                            :note => 'Strong in screening' }
    assert_response :redirect
    application = @application.reload
    assert_equal @stage_offer.id, application.stage_id
    assert_equal 'Strong in screening', application.note
  end

  test 'rejecting an application records the reason' do
    post "/wkrecruitment/applications/#{@application.id}/reject", :params => { :rejection_reason => 'skills',
                                                                              :note => 'No Ruby' }
    assert_response :redirect
    application = @application.reload
    assert_equal 'rejected', application.status
    assert_equal 'skills', application.rejection_reason
    assert_equal 'No Ruby', application.rejection_note
  end

  test 'withdrawing an application marks it withdrawn' do
    post "/wkrecruitment/applications/#{@application.id}/withdraw"
    assert_response :redirect
    assert_equal 'withdrawn', @application.reload.status
  end

  test 'an interview is added from the application page' do
    post "/wkrecruitment/applications/#{@application.id}/interviews", :params => { :interview => {
      :scheduled_date => (Date.current + 2).to_s, :scheduled_time => '10:30', :duration_minutes => 60,
      :interview_kind => 'video', :meeting_place => 'https://meet.example.com/x', :interviewer_ids => [@admin.id]
    } }
    assert_response :redirect
    interview = WkRecruitmentInterview.where(:application_id => @application.id).first
    assert_not_nil interview
    assert_equal 60, interview.duration_minutes
    assert_equal 'video', interview.interview_kind
  end

  test 'an offer is created as a draft and the page shows it' do
    post "/wkrecruitment/applications/#{@application.id}/offers", :params => { :offer => {
      :proposed_start_on => (Date.current + 30).to_s, :position_id => nil, :notes => 'Start in January'
    } }
    assert_response :redirect
    offer = WkRecruitmentOffer.where(:application_id => @application.id).first
    assert_not_nil offer
    assert_equal 'draft', offer.status
    get "/wkrecruitment/applications/#{@application.id}"
    assert_response :success
    assert_includes response.body, 'draft'
    assert_includes response.body, 'Send offer'
    assert_includes response.body, 'Withdraw offer'
  end

  test 'the offer workflow sends then accepts an offer' do
    offer = WkRecruitmentOffer.create!(:application_id => @application.id, :status => 'draft',
                                       :proposed_start_on => Date.current + 14)
    post "/wkrecruitment/offers/#{offer.id}/transition", :params => { :event => 'send' }
    assert_response :redirect
    assert_equal 'sent', offer.reload.status
    post "/wkrecruitment/offers/#{offer.id}/transition", :params => { :event => 'accept' }
    assert_equal 'accepted', offer.reload.status
    assert WkHrAuditLog.where(:action => 'recruitment.offer_accept').exists?
  end

  test 'an offer can be declined and withdrawn, and an invalid step is refused' do
    offer = WkRecruitmentOffer.create!(:application_id => @application.id, :status => 'draft')
    post "/wkrecruitment/offers/#{offer.id}/transition", :params => { :event => 'accept' }
    assert_equal 'draft', offer.reload.status, 'a draft cannot be accepted'
    post "/wkrecruitment/offers/#{offer.id}/transition", :params => { :event => 'withdraw' }
    assert_equal 'withdrawn', offer.reload.status

    sent = WkRecruitmentOffer.create!(:application_id => @application.id, :status => 'sent')
    post "/wkrecruitment/offers/#{sent.id}/transition", :params => { :event => 'decline' }
    assert_equal 'declined', sent.reload.status
  end

  test 'anonymizing a candidate clears the personal data' do
    post "/wkrecruitment/candidates/#{@candidate.id}/anonymize"
    assert_response :redirect
    candidate = @candidate.reload
    assert_nil candidate.email
    assert_nil candidate.phone
    assert_equal @candidate.id.to_s, candidate.last_name
    assert WkHrAuditLog.where(:action => 'recruitment.candidate_anonymized').exists?
  end

  test 'closing a requisition sets its status to closed' do
    post "/wkrecruitment/requisitions/#{@requisition.id}/close", :params => { :reason => 'Filled internally' }
    assert_response :redirect
    assert_equal 'closed', @requisition.reload.status
  end
end
