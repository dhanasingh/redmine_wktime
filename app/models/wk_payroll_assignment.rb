class WkPayrollAssignment < ApplicationRecord
  belongs_to :user
  belongs_to :payroll_group, :class_name => 'WkPayrollGroup', :foreign_key => 'payroll_group_id', :optional => true
  validates_presence_of :user_id, :effective_from

  scope :current, -> { where('effective_from <= ? AND (effective_to IS NULL OR effective_to >= ?)', Date.current, Date.current) }

  def current?
    effective_from.present? && effective_from <= Date.current && (effective_to.nil? || effective_to >= Date.current)
  end
end
