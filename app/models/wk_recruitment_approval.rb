class WkRecruitmentApproval < ApplicationRecord
  STATUSES = %w[pending approved rejected].freeze
  belongs_to :requisition, :class_name => 'WkRecruitmentRequisition', :foreign_key => 'requisition_id'
  belongs_to :approver, :class_name => 'User', :foreign_key => 'approver_id', :optional => true
  validates_presence_of :requisition_id
  validates_inclusion_of :status, :in => STATUSES
end
