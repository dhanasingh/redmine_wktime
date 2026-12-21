class WkPayslipTemplate < ApplicationRecord
  # The sections a payslip can show, in the order they appear on it.
  SECTIONS = %w[company employee statutory period earnings deductions totals employer_contributions
                ytd attendance payment custom footer].freeze

  validates_presence_of :name
  scope :active, -> { where(:active => true) }

  def section_list
    (sections.presence || SECTIONS.join(',')).to_s.split(',').reject(&:blank?)
  end

  def section_order_list
    (section_order.presence || SECTIONS.join(',')).to_s.split(',').reject(&:blank?)
  end
end
