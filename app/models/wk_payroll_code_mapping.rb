# One export column of a payroll group: the payroll system event code and the
# heading the column carries in the export file.
class WkPayrollCodeMapping < ApplicationRecord
  belongs_to :payroll_group, :class_name => 'WkPayrollGroup', :foreign_key => 'payroll_group_id'

  validates_presence_of :payroll_group_id

  scope :ordered, -> { order(:position, :id) }
end
