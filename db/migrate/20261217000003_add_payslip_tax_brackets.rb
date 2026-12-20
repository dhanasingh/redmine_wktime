class AddPayslipTaxBrackets < ActiveRecord::Migration[7.0]
  def up
    unless table_exists?(:wk_payslip_tax_brackets)
      create_table :wk_payslip_tax_brackets do |t|
        t.integer :payslip_country_id, :null => false
        t.decimal :from_amount, :precision => 14, :scale => 2, :default => 0
        t.decimal :to_amount, :precision => 14, :scale => 2
        t.decimal :rate, :precision => 6, :scale => 3, :default => 0
        t.integer :sort_order, :default => 0
        t.timestamps
      end
      add_index :wk_payslip_tax_brackets, :payslip_country_id, :name => 'idx_wk_payslip_tax_brackets_country'
    end
  end

  def down
    drop_table :wk_payslip_tax_brackets if table_exists?(:wk_payslip_tax_brackets)
  end
end
