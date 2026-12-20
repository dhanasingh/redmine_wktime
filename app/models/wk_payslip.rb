class WkPayslip < ApplicationRecord
  STATUSES = %w[draft issued paid].freeze
  belongs_to :user
  belongs_to :payroll_run, :class_name => 'WkPayrollRun', :foreign_key => 'payroll_run_id', :optional => true
  validates_presence_of :user_id, :period_name
  validates_inclusion_of :status, :in => STATUSES
  has_many :lines, -> { order(:sort_order, :id) }, :class_name => 'WkPayslipLine', :foreign_key => 'payslip_id', :dependent => :destroy

  scope :recent, -> { order(:issued_on => :desc, :id => :desc) }

  def calculated?
    calculated_at.present?
  end

  # Gross and deductions are the sums of the earning and deduction lines, so a
  # manual line changes the totals too.
  def recalculate_totals!
    gross_total = lines.where(:kind => 'earning').sum(:amount).to_f
    deduction_total = lines.where(:kind => 'deduction').sum(:amount).to_f
    update(:gross => gross_total.round(2), :deductions => deduction_total.round(2),
           :net => (gross_total - deduction_total).round(2))
  end

  # Company shown next to a payslip: the payslip's own company column, else the
  # legal entity the employee belongs to (wk_users.legal_entity_id).
  def company_name
    return company if company.present?
    wk = WkUser.where(:user_id => user_id).first
    return '' if wk.nil? || wk.legal_entity_id.blank?
    WkCrmEnumeration.where(:id => wk.legal_entity_id).pluck(:name).first.to_s
  end
end
