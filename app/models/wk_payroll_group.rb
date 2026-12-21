class WkPayrollGroup < ApplicationRecord
  # Country whose tax rule applies to this group (matches wk_payslip_countries.code).
  has_many :code_mappings, -> { order(:position, :id) }, :class_name => 'WkPayrollCodeMapping',
           :foreign_key => 'payroll_group_id', :dependent => :destroy
  belongs_to :rule_pack, :class_name => 'WkPayrollRulePack', :foreign_key => 'rule_pack_id', :optional => true

  FREQUENCIES = %w[monthly weekly biweekly quarterly yearly].freeze
  FORMATS = %w[csv xlsx].freeze

  validates_presence_of :name
  scope :active, -> { where(:active => true) }

  # The composed heading the scrap shows for a group:
  # "<name> <code> · <Frequency> · <FORMAT> (standard columns)".
  def composed_name
    [name, code].reject(&:blank?).join(' ')
  end

  def composed_detail
    parts = []
    parts << frequency.to_s.capitalize if frequency.present?
    parts << I18n.t(:label_wk_standard_columns, :kind => export_format.to_s.upcase) if export_format.present?
    parts.join(' · ')
  end

  # The payroll page heading under the group name: code, frequency and export format.
  def index_detail
    parts = []
    parts << code if code.present?
    parts << frequency.to_s.capitalize if frequency.present?
    parts << I18n.t(:label_wk_standard_columns, :kind => export_format.to_s.upcase) if export_format.present?
    parts.join(' · ')
  end

  def heading
    [name, index_detail].reject(&:blank?).join(' · ')
  end

  # The pay period that contains a day, on this group's frequency: a monthly
  # group pays its calendar months, a weekly group Monday to Sunday, and so on.
  def period_bounds_for(day)
    day = day.to_date
    case frequency
    when 'weekly'
      start = day.beginning_of_week(:monday)
      [start, start + 6]
    when 'biweekly'
      anchor = (first_period_on || day).to_date
      offset = ((day - anchor).to_i / 14) * 14
      start = anchor + offset
      [start, start + 13]
    when 'quarterly'
      start = Date.new(day.year, ((day.month - 1) / 3) * 3 + 1, 1)
      [start, (start + 2.months).end_of_month]
    when 'yearly'
      [Date.new(day.year, 1, 1), Date.new(day.year, 12, 31)]
    else
      [day.beginning_of_month, day.end_of_month]
    end
  end
end
