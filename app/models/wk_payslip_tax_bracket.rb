class WkPayslipTaxBracket < ApplicationRecord
  belongs_to :payslip_country, :class_name => 'WkPayslipCountry', :foreign_key => 'payslip_country_id'

  validates_presence_of :payslip_country_id
  validates_numericality_of :rate, :greater_than_or_equal_to => 0

  scope :ordered, -> { order(:from_amount, :id) }
end
