class PayrollWave4Codes < ActiveRecord::Migration[5.2]
  def up
    add_column :wk_payroll_rule_packs, :code, :string unless column_exists?(:wk_payroll_rule_packs, :code)
    add_column :wk_payroll_code_mappings, :redmine_code, :string unless column_exists?(:wk_payroll_code_mappings, :redmine_code)
  end

  def down
    remove_column :wk_payroll_rule_packs, :code if column_exists?(:wk_payroll_rule_packs, :code)
    remove_column :wk_payroll_code_mappings, :redmine_code if column_exists?(:wk_payroll_code_mappings, :redmine_code)
  end
end
