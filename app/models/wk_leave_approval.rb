class WkLeaveApproval < ApplicationRecord
  STATES = %w[waiting pending approved rejected skipped].freeze
  RULES = %w[any all].freeze

  belongs_to :leave_req, :class_name => 'WkLeaveReq', :foreign_key => 'leave_req_id'
  belongs_to :step, :class_name => 'WkLeaveFlowStep', :foreign_key => 'step_id', :optional => true
  belongs_to :approver, :class_name => 'User', :foreign_key => 'approver_user_id', :optional => true
  has_many :decisions, :class_name => 'WkLeaveApprovalDecision', :foreign_key => 'approval_id', :dependent => :destroy

  validates_inclusion_of :state, :in => STATES
  validates_presence_of :leave_req_id, :position
  validates_uniqueness_of :position, :scope => :leave_req_id

  scope :for_req, ->(leave_req) { where(:leave_req_id => leave_req.id).order(:position) }
  scope :pending_step, -> { where(:state => 'pending') }

  def candidate_ids
    ids = approver_user_ids.to_s.split(',').reject(&:blank?).map(&:to_i)
    ids.any? ? ids : [approver_user_id].compact
  end

  def decided_user_ids
    decisions.where(:decision => 'A').pluck(:user_id)
  end

  def remaining_user_ids
    candidate_ids - decided_user_ids
  end
end
