class PayslipRevisionChain < ActiveRecord::Migration[7.0]
  def up
    add_column :wk_payslips, :revision_of_id, :integer unless column_exists?(:wk_payslips, :revision_of_id)
    add_column :wk_payslips, :sha256, :string unless column_exists?(:wk_payslips, :sha256)
    add_index :wk_payslips, :reference, :name => 'idx_wk_payslips_reference' unless index_exists?(:wk_payslips, :reference, :name => 'idx_wk_payslips_reference')
  end

  def down
    remove_index :wk_payslips, :name => 'idx_wk_payslips_reference' if index_exists?(:wk_payslips, :reference, :name => 'idx_wk_payslips_reference')
    remove_column :wk_payslips, :sha256 if column_exists?(:wk_payslips, :sha256)
    remove_column :wk_payslips, :revision_of_id if column_exists?(:wk_payslips, :revision_of_id)
  end
end
