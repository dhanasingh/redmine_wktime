class WkPayslipLine < ApplicationRecord
  KINDS = %w[earning deduction employer].freeze
  SOURCES = %w[component unpaid_leave tax].freeze

  belongs_to :payslip, :class_name => 'WkPayslip', :foreign_key => 'payslip_id'
  belongs_to :component, :class_name => 'WkCompensationComponent', :foreign_key => 'component_id', :optional => true

  validates_presence_of :payslip_id
  validates_inclusion_of :kind, :in => KINDS

  scope :ordered, -> { order(:sort_order, :id) }
  scope :earnings, -> { where(:kind => 'earning') }
  scope :deductions, -> { where(:kind => 'deduction') }
end
