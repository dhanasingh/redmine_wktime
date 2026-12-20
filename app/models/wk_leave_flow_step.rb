class WkLeaveFlowStep < ApplicationRecord
  APPROVER_KINDS = %w[manager role user hr_admin].freeze
  DECISION_RULES = %w[any all].freeze

  belongs_to :flow, :class_name => 'WkLeaveFlow', :foreign_key => 'flow_id'

  validates_presence_of :flow_id, :position
  validates_inclusion_of :approver_kind, :in => APPROVER_KINDS
  validates_inclusion_of :decision_rule, :in => DECISION_RULES
end
