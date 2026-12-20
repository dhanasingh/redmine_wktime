# A legal entity that issues payslips: company details, the payslip reference
# pattern and the financial year start month used when numbering payslips.
class WkPayslipEntity < ApplicationRecord
  DEFAULT_REFERENCE_PATTERN = '{ENTITY}-{YYYY}{MM}-{NUMBER:6}'.freeze
  STATUSES = %w[active archived].freeze
  LOGO_LIMIT = 512 * 1024

  validates_presence_of :name, :code, :reference_pattern
  validates_uniqueness_of :code
  validates_length_of :name, :maximum => 150
  validates_length_of :legal_name, :maximum => 200
  validates_length_of :code, :maximum => 30
  validates_length_of :region_code, :maximum => 10
  validates_inclusion_of :status, :in => STATUSES
  validates_inclusion_of :fiscal_year_start_month, :in => 1..12
  validate :code_and_currency_shape

  # Only letters, digits, underscore, dot and hyphen are allowed in the code.
  def code_and_currency_shape
    allowed = ('A'..'Z').to_a + ('a'..'z').to_a + ('0'..'9').to_a + ['_', '.', '-']
    if code.present? && code.chars.any? { |c| !allowed.include?(c) }
      errors.add(:code, 'may contain letters, digits, underscore, dot and hyphen only')
    end
    errors.add(:country_code, 'must be two letters') if country_code.present? && country_code.length != 2
    errors.add(:default_currency, 'must be three letters') if default_currency.present? && default_currency.length != 3
  end

  def active?
    status == 'active'
  end

  def month_names
    Date::MONTHNAMES
  end
end
