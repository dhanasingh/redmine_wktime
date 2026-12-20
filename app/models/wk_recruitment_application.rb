class WkRecruitmentApplication < ApplicationRecord
  STATUSES = %w[active rejected hired withdrawn].freeze

  belongs_to :requisition, :class_name => 'WkRecruitmentRequisition', :foreign_key => 'requisition_id'
  belongs_to :candidate, :class_name => 'WkRecruitmentCandidate', :foreign_key => 'candidate_id'
  belongs_to :stage, :class_name => 'WkRecruitmentStage', :foreign_key => 'stage_id', :optional => true

  validates_presence_of :requisition_id, :candidate_id
  validates_inclusion_of :status, :in => STATUSES
  validates_uniqueness_of :candidate_id, :scope => :requisition_id
end
