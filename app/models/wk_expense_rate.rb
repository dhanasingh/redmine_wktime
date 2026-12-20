# Exchange rate to EUR: 1 unit of the currency = rate x EUR, from effective_on.
class WkExpenseRate < ApplicationRecord
  validates_presence_of :currency, :rate, :effective_on

  # The newest rate of the currency on or before the given date.
  def self.rate_for(currency, date = Date.current)
    code = currency.to_s.strip.upcase
    return nil if code.empty? || code == 'EUR'
    where(:currency => code).where('effective_on <= ?', date).order(:effective_on => :desc, :id => :desc).first
  end

  # Converts an amount in the currency to EUR, nil when no rate exists.
  def self.to_eur(amount, currency, date = Date.current)
    code = currency.to_s.strip.upcase
    return amount.to_f if code.empty? || code == 'EUR'
    rate = rate_for(code, date)
    rate.nil? ? nil : (amount.to_f * rate.rate.to_f).round(2)
  end
end
