class WkPayrollRun < ApplicationRecord
  STATUSES = %w[draft processing verified completed cancelled].freeze
  belongs_to :period, :class_name => 'WkPayrollPeriod', :foreign_key => 'period_id'
  has_many :payslips, :class_name => 'WkPayslip', :foreign_key => 'payroll_run_id', :dependent => :destroy
  validates_presence_of :period_id
  validates_inclusion_of :status, :in => STATUSES
end
