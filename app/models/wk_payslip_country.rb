class WkPayslipCountry < ApplicationRecord
  has_many :tax_brackets, -> { order(:from_amount, :id) }, :class_name => 'WkPayslipTaxBracket',
           :foreign_key => 'payslip_country_id', :dependent => :destroy

  validates_presence_of :country, :code

  # Tax for a gross amount: progressive bands when brackets are configured
  # (each band applies to the slice between its from_amount and to_amount, the
  # last band open ended), otherwise the flat tax_rate on the taxable amount.
  # tax_allowance is always deducted first.
  def tax_for(gross)
    taxable = gross.to_f - tax_allowance.to_f
    return 0.0 if taxable <= 0
    bands = tax_brackets.to_a
    return (taxable * tax_rate.to_f / 100.0).round(2) if bands.empty?
    total = 0.0
    bands.each do |band|
      lower = band.from_amount.to_f
      next if taxable <= lower
      upper = band.to_amount.present? ? band.to_amount.to_f : nil
      slice_top = upper.nil? || taxable < upper ? taxable : upper
      slice = slice_top - lower
      total += slice * band.rate.to_f / 100.0 if slice > 0
    end
    total.round(2)
  end
end
