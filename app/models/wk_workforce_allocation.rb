class WkWorkforceAllocation < ApplicationRecord
  MODES = %w[percent hours].freeze
  STATUSES = %w[planned confirmed cancelled].freeze

  belongs_to :project
  belongs_to :employee, :class_name => 'User', :foreign_key => 'employee_id'

  validates_presence_of :project_id, :employee_id, :start_on
  validates_inclusion_of :allocation_mode, :in => MODES
  validates_inclusion_of :status, :in => STATUSES
  scope :current, -> { where('start_on <= ? AND (end_on IS NULL OR end_on >= ?)', Date.current, Date.current) }
  scope :recent, -> { order(:start_on => :desc, :id => :desc) }
end
