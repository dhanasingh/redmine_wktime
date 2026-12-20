class WkWorkforceConflict < ApplicationRecord
  KINDS = %w[overallocation leave_conflict milestone low_logged unallocated over_hours overbooked].freeze
  SEVERITIES = %w[info warning critical].freeze
  STATES = %w[open acknowledged resolved].freeze

  belongs_to :employee, :class_name => 'User', :foreign_key => 'employee_id'
  belongs_to :project, :optional => true

  validates_presence_of :employee_id
  validates_inclusion_of :kind, :in => KINDS
  validates_inclusion_of :severity, :in => SEVERITIES
  validates_inclusion_of :state, :in => STATES
  scope :open, -> { where(:state => 'open') }
end
