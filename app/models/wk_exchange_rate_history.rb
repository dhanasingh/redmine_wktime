class WkExchangeRateHistory < ActiveRecord::Base
  validates :from_c, :to_c, :ex_rate, :rate_date, presence: true

  # Lookup rate on or before a given date
  def self.rate_on(from_c, to_c, date = Date.current)
    where(from_c: from_c, to_c: to_c)
      .where('rate_date <= ?', date)
      .order(rate_date: :desc, id: :desc)
      .first
      &.ex_rate
  end
end
