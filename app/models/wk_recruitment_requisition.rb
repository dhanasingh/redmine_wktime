class WkRecruitmentRequisition < ApplicationRecord
  STATUSES = %w[draft pending_approval open on_hold closed cancelled].freeze

  belongs_to :department, :class_name => 'WkCrmEnumeration', :foreign_key => 'department_id', :optional => true
  belongs_to :position, :class_name => 'WkCrmEnumeration', :foreign_key => 'position_id', :optional => true
  belongs_to :location, :class_name => 'WkLocation', :foreign_key => 'location_id', :optional => true
  belongs_to :hiring_manager, :class_name => 'User', :foreign_key => 'hiring_manager_id', :optional => true
  has_many :applications, :class_name => 'WkRecruitmentApplication', :foreign_key => 'requisition_id', :dependent => :destroy
  has_many :approvals, :class_name => 'WkRecruitmentApproval', :foreign_key => 'requisition_id', :dependent => :destroy

  validates_presence_of :title
  validates_inclusion_of :status, :in => STATUSES
  scope :recent, -> { order(:id => :desc) }

  def recruiter_id_list
    recruiter_ids.to_s.split(',').reject(&:blank?).map(&:to_i)
  end

  def pipeline_count
    applications.where(:status => 'active').count
  end
end
