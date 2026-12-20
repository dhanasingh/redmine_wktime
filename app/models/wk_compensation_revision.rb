class WkCompensationRevision < ApplicationRecord
  PAY_BASIS = %w[monthly annual hourly daily].freeze
  STATUSES = %w[draft submitted approved rejected applied].freeze
  REASONS = %w[initial merit promotion market adjustment correction appraisal other].freeze

  belongs_to :employee, :class_name => 'User', :foreign_key => 'employee_id'
  belongs_to :structure, :class_name => 'WkCompensationStructure', :foreign_key => 'structure_id', :optional => true
  belongs_to :payroll_group, :class_name => 'WkPayrollGroup', :foreign_key => 'payroll_group_id', :optional => true
  belongs_to :created_by, :class_name => 'User', :foreign_key => 'created_by_user_id', :optional => true

  validates_presence_of :employee_id
  validates_inclusion_of :pay_basis, :in => PAY_BASIS
  validates_inclusion_of :status, :in => STATUSES
  scope :recent, -> { order(:effective_from => :desc, :id => :desc) }
end
