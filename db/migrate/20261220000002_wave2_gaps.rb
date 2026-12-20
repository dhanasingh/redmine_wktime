class Wave2Gaps < ActiveRecord::Migration[5.2]
  def change
    add_column :wk_payroll_groups, :code, :string
    add_column :wk_payroll_groups, :frequency, :string, :default => 'monthly'
    add_column :wk_payroll_groups, :export_format, :string, :default => 'csv'
    add_column :wk_training_assignments, :approval_state, :string
  end
end
