class WkRecruitmentStage < ApplicationRecord
  KINDS = %w[screening interview assessment offer hired rejected].freeze
  STATUSES = %w[active inactive].freeze

  has_many :applications, :class_name => 'WkRecruitmentApplication', :foreign_key => 'stage_id'

  validates_presence_of :name
  validates_inclusion_of :stage_kind, :in => KINDS
  validates_inclusion_of :status, :in => STATUSES
  scope :ordered, -> { order(:sort_order, :id) }
  scope :active, -> { where(:status => 'active') }
end
