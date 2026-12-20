class WkLeaveApprovalDecision < ApplicationRecord
  DECISIONS = %w[A R].freeze

  belongs_to :approval, :class_name => 'WkLeaveApproval', :foreign_key => 'approval_id'
  belongs_to :user

  validates_presence_of :approval_id, :user_id, :decided_at
  validates_inclusion_of :decision, :in => DECISIONS
  validates_uniqueness_of :user_id, :scope => :approval_id
end
