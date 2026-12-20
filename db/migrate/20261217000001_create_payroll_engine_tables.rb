class CreatePayrollEngineTables < ActiveRecord::Migration[7.0]
  def up
    unless table_exists?(:wk_payroll_rule_packs)
      create_table :wk_payroll_rule_packs do |t|
        t.string :name, :null => false
        t.integer :payroll_group_id
        t.string :country_code
        t.string :currency
        t.date :effective_from
        t.date :effective_to
        t.integer :priority, :default => 0
        t.boolean :active, :default => true
        t.text :description
        t.integer :created_by_user_id
        t.timestamps
      end
      add_index :wk_payroll_rule_packs, :payroll_group_id, :name => 'idx_wk_payroll_rule_packs_group'
    end

    unless table_exists?(:wk_payroll_rule_lines)
      create_table :wk_payroll_rule_lines do |t|
        t.integer :rule_pack_id, :null => false
        t.integer :component_id, :null => false
        t.string :use, :default => 'yes'
        t.decimal :override_percent, :precision => 8, :scale => 4
        t.integer :sort_order, :default => 0
        t.timestamps
      end
      add_index :wk_payroll_rule_lines, [:rule_pack_id, :component_id], :name => 'idx_wk_payroll_rule_lines_unique', :unique => true
    end

    unless table_exists?(:wk_payslip_lines)
      create_table :wk_payslip_lines do |t|
        t.integer :payslip_id, :null => false
        t.integer :component_id
        t.string :code
        t.string :name
        t.string :kind
        t.string :basis
        t.decimal :amount, :precision => 14, :scale => 2, :default => 0
        t.string :source, :default => 'component'
        t.integer :sort_order, :default => 0
        t.string :note
        t.timestamps
      end
      add_index :wk_payslip_lines, :payslip_id, :name => 'idx_wk_payslip_lines_payslip'
    end

    add_column :wk_payslip_countries, :tax_rate, :decimal, :precision => 6, :scale => 3 unless column_exists?(:wk_payslip_countries, :tax_rate)
    add_column :wk_payslip_countries, :tax_allowance, :decimal, :precision => 14, :scale => 2 unless column_exists?(:wk_payslip_countries, :tax_allowance)
    add_column :wk_payroll_groups, :country_code, :string unless column_exists?(:wk_payroll_groups, :country_code)
    add_column :wk_payslips, :currency, :string unless column_exists?(:wk_payslips, :currency)
    add_column :wk_payslips, :calculated_at, :datetime unless column_exists?(:wk_payslips, :calculated_at)
  end

  def down
    remove_column :wk_payslips, :calculated_at if column_exists?(:wk_payslips, :calculated_at)
    remove_column :wk_payslips, :currency if column_exists?(:wk_payslips, :currency)
    remove_column :wk_payroll_groups, :country_code if column_exists?(:wk_payroll_groups, :country_code)
    remove_column :wk_payslip_countries, :tax_allowance if column_exists?(:wk_payslip_countries, :tax_allowance)
    remove_column :wk_payslip_countries, :tax_rate if column_exists?(:wk_payslip_countries, :tax_rate)
    %w[wk_payslip_lines wk_payroll_rule_lines wk_payroll_rule_packs].each do |t|
      drop_table t if table_exists?(t)
    end
  end
end
