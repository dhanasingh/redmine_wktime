class PayslipRevisionPages < ActiveRecord::Migration[5.2]
  def up
    add_column :wk_payslips, :revision, :integer, :default => 1, :null => false unless column_exists?(:wk_payslips, :revision)
    add_column :wk_payslips, :pages, :integer unless column_exists?(:wk_payslips, :pages)
  end

  def down
    remove_column :wk_payslips, :revision if column_exists?(:wk_payslips, :revision)
    remove_column :wk_payslips, :pages if column_exists?(:wk_payslips, :pages)
  end
end
