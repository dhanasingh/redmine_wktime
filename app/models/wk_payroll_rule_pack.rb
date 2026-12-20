class WkPayrollRulePack < ApplicationRecord
  USES = %w[yes no optional].freeze

  belongs_to :payroll_group, :class_name => 'WkPayrollGroup', :foreign_key => 'payroll_group_id', :optional => true
  has_many :lines, -> { order(:sort_order, :id) }, :class_name => 'WkPayrollRuleLine', :foreign_key => 'rule_pack_id', :dependent => :destroy

  validates_presence_of :name

  scope :active, -> { where(:active => true) }
  scope :effective_on, ->(date) { where('effective_from IS NULL OR effective_from <= ?', date).where('effective_to IS NULL OR effective_to >= ?', date) }
  scope :ordered, -> { order(:priority => :asc, :id => :asc) }

  # The pack that applies to an employee's payroll group on a date: the group's
  # own pack first, then a pack with no group, then any active pack.
  def self.for_group_on(group_id, date)
    candidates = active.effective_on(date).ordered.to_a
    exact = candidates.detect { |p| p.payroll_group_id.present? && p.payroll_group_id.to_i == group_id.to_i }
    return exact if exact.present?
    candidates.detect { |p| p.payroll_group_id.blank? } || candidates.first
  end
end
