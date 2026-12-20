require_relative '../wktime_test_helper'

class WkLeaveApprovalTest < WktimeTestCase
  setup do
    @employee = create_test_user('appr_emp')
    @approver = create_test_user('appr_boss')
    @second = create_test_user('appr_second')
    @issue = create_leave_type_issue('Annual leave')
    @request = create_leave_request(@employee, @issue, Date.new(2026, 6, 1), Date.new(2026, 6, 3))
  end

  def create_leave_request(user, issue, from, to)
    request = WkLeaveReq.new(:user_id => user.id, :leave_type_id => issue.id, :start_date => from, :end_date => to)
    request.save(:validate => false)
    request
  end

  def flow_with_steps(steps, attributes = {})
    flow = WkLeaveFlow.create!({ :name => 'Flow', :purpose => 'request', :priority => 1, :status => 'active',
                                 :allow_self_approval => false }.merge(attributes))
    steps.each_with_index do |step, index|
      WkLeaveFlowStep.create!({ :flow_id => flow.id, :position => index + 1, :decision_rule => 'any' }.merge(step))
    end
    flow
  end

  test 'single approver flow completes the request' do
    flow_with_steps([{ :approver_kind => 'user', :user_id => @approver.id }])
    assert_not_nil WkLeaveApprovalEngine.start(@request)
    assert_equal :complete, WkLeaveApprovalEngine.decide(@request, @approver, 'A')
    assert_equal 'approved', WkLeaveApproval.where(:leave_req_id => @request.id).first.state
  end

  test 'two steps advance to the next approver' do
    flow_with_steps([{ :approver_kind => 'user', :user_id => @approver.id },
                     { :approver_kind => 'user', :user_id => @second.id }])
    WkLeaveApprovalEngine.start(@request)
    assert_equal :next_step, WkLeaveApprovalEngine.decide(@request, @approver, 'A')
    assert_equal :complete, WkLeaveApprovalEngine.decide(@request, @second, 'A')
  end

  test 'a user who is not a candidate cannot decide' do
    flow_with_steps([{ :approver_kind => 'user', :user_id => @approver.id }])
    WkLeaveApprovalEngine.start(@request)
    assert_equal :not_authorized, WkLeaveApprovalEngine.decide(@request, @second, 'A')
  end

  test 'decision rule all waits for every candidate' do
    flow_with_steps([{ :approver_kind => 'user', :user_id => @approver.id, :decision_rule => 'all' }])
    WkLeaveApprovalEngine.start(@request)
    row = WkLeaveApproval.where(:leave_req_id => @request.id).first
    row.update!(:approver_user_ids => "#{@approver.id},#{@second.id}")
    assert_equal :awaiting_others, WkLeaveApprovalEngine.decide(@request, @approver, 'A')
    assert_equal 'pending', row.reload.state
    assert_equal :complete, WkLeaveApprovalEngine.decide(@request, @second, 'A')
  end

  test 'self approval is blocked when the flow forbids it' do
    flow_with_steps([{ :approver_kind => 'user', :user_id => @employee.id }], :allow_self_approval => false)
    WkLeaveApprovalEngine.start(@request)
    assert_equal :self_approval_blocked, WkLeaveApprovalEngine.decide(@request, @employee, 'A')
  end

  test 'a rejection ends the flow' do
    flow_with_steps([{ :approver_kind => 'user', :user_id => @approver.id }])
    WkLeaveApprovalEngine.start(@request)
    assert_equal :rejected, WkLeaveApprovalEngine.decide(@request, @approver, 'R')
    assert_equal 'rejected', WkLeaveApproval.where(:leave_req_id => @request.id).first.state
  end
end
