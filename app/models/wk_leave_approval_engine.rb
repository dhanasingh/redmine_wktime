class WkLeaveApprovalEngine
  # Matches a leave request to an active approval flow, opens the step rows and
  # decides each step. When no flow matches, the existing supervisor / A_ATTEND
  # approval behaviour is left untouched.
  def self.active_for?(leave_req)
    return false if leave_req.blank? || leave_req.id.blank?
    WkLeaveApproval.where(:leave_req_id => leave_req.id).where(:state => %w[waiting pending]).exists?
  end

  def self.start(leave_req)
    return nil if leave_req.blank? || leave_req.id.blank?

    WkLeaveApproval.where(:leave_req_id => leave_req.id).delete_all

    flow = match_flow(leave_req)
    return nil if flow.nil?

    steps = flow.steps.to_a
    return nil if steps.empty?

    steps.each_with_index do |step, idx|
      candidates = candidate_ids(step.approver_kind, step, leave_req)
      WkLeaveApproval.create!(
        :leave_req_id => leave_req.id,
        :step_id => step.id,
        :position => idx + 1,
        :approver_user_id => candidates.first,
        :approver_user_ids => candidates.join(','),
        :decision_rule => step.decision_rule.presence || 'any',
        :state => idx.zero? ? 'pending' : 'waiting'
      )
    end
    apply_escalations(leave_req)
    flow
  end

  def self.match_flow(leave_req)
    days = request_days(leave_req)
    WkLeaveFlow.where(:purpose => 'request', :status => 'active').order(:priority => :asc, :id => :asc).to_a.detect do |flow|
      types = flow.leave_type_id_list
      type_ok = types.empty? || types.include?(leave_req.leave_type_id)
      days_ok = flow.min_days.to_i <= days
      type_ok && days_ok
    end
  end

  # Returns the approval row the given user may act on, after applying any
  # escalation whose window has passed.
  def self.current_for(leave_req)
    return nil if leave_req.blank? || leave_req.id.blank?
    apply_escalations(leave_req)
    WkLeaveApproval.where(:leave_req_id => leave_req.id, :state => 'pending').order(:position => :asc).first
  end

  def self.decide(leave_req, user, decision, comment = nil)
    approval = current_for(leave_req)
    return :no_flow if approval.nil?

    return :not_authorized unless approval.candidate_ids.include?(user.id)

    flow = approval.step&.flow
    if user.id == leave_req.user_id && (flow.nil? || !flow.allow_self_approval)
      return :self_approval_blocked
    end

    if decision == 'A'
      record_decision(approval, user, 'A', comment)
      if approval.decision_rule == 'all' && approval.remaining_user_ids.any?
        return :awaiting_others
      end
      approval.update(:state => 'approved', :decided_at => Time.current, :comment => comment)
      next_row = WkLeaveApproval.where(:leave_req_id => leave_req.id, :state => 'waiting').order(:position => :asc).first
      if next_row
        next_row.update(:state => 'pending')
        apply_escalations(leave_req)
        :next_step
      else
        :complete
      end
    else
      record_decision(approval, user, 'R', comment)
      approval.update(:state => 'rejected', :decided_at => Time.current, :comment => comment)
      WkLeaveApproval.where(:leave_req_id => leave_req.id, :state => %w[waiting pending]).where.not(:id => approval.id).update_all(:state => 'skipped')
      :rejected
    end
  end

  def self.record_decision(approval, user, decision, comment)
    return if approval.decisions.exists?(:user_id => user.id)
    approval.decisions.create!(:user_id => user.id, :decision => decision, :comment => comment, :decided_at => Time.current)
  end

  def self.can_decide?(leave_req, user)
    approval = current_for(leave_req)
    approval.present? && approval.candidate_ids.include?(user.id)
  end

  def self.apply_escalations(leave_req)
    rows = WkLeaveApproval.where(:leave_req_id => leave_req.id, :state => 'pending').to_a
    rows.each do |row|
      step = row.step
      next if step.nil? || step.escalate_after_hours.to_i <= 0
      next if row.escalated_at.present?
      next if row.created_at.nil? || row.created_at + step.escalate_after_hours.to_i.hours > Time.current

      target = resolve_escalation(step, leave_req)
      next if target.nil?
      row.update(:approver_user_id => target, :approver_user_ids => target.to_s, :escalated_at => Time.current)
      notify_escalation(target, leave_req, row)
    end
  end

  def self.notify_escalation(user_id, leave_req, row)
    user = User.find_by(:id => user_id)
    return if user.nil? || user.mail.blank?
    return unless ActionMailer::Base.perform_deliveries
    WkMailer.leave_approval_escalated(user, leave_req, row.position).deliver_now
  rescue StandardError => e
    Rails.logger.error "Leave escalation mail failed: #{e.message}"
  end

  def self.resolve_approver(step, leave_req)
    ids = candidate_ids(step.approver_kind, step, leave_req)
    ids.first
  end

  def self.resolve_escalation(step, leave_req)
    ids = candidate_ids(step.escalate_to_kind, step, leave_req, :escalate)
    ids.first
  end

  def self.candidate_ids(kind, step, leave_req, prefix = nil)
    case kind.to_s
    when 'manager'
      manager_id = leave_req.user.parent_id
      manager_id.present? ? [manager_id] : hr_admin_ids
    when 'role'
      role_id = prefix == :escalate ? step.escalate_role_id : step.role_id
      role_id.present? ? WkUser.where(:role_id => role_id).pluck(:user_id) : []
    when 'user'
      user_id = prefix == :escalate ? step.escalate_user_id : step.user_id
      user_id.present? ? [user_id] : []
    when 'hr_admin'
      hr_admin_ids
    else
      []
    end
  end

  # Users granted 'A_ATTEND' through a group — the same permission the leave
  # screens already use for approval rights.
  def self.hr_admin_ids
    permission = WkPermission.find_by(:short_name => 'A_ATTEND')
    return [] if permission.nil?
    group_ids = WkGroupPermission.where(:permission_id => permission.id).pluck(:group_id)
    return [] if group_ids.empty?
    ActiveRecord::Base.connection.select_values(
      "SELECT DISTINCT user_id FROM groups_users WHERE group_id IN (#{group_ids.map { |id| id.to_i }.join(',')})"
    ).map(&:to_i)
  end

  def self.request_days(leave_req)
    WkLeaveRule.request_days(leave_req)
  rescue StandardError
    0
  end
end
