class PayrollRunWorkflow < ActiveRecord::Migration[5.2]
  def up
    %i[verified_at cancel_reason].each do |column|
      add_column :wk_payroll_runs, column, (column == :verified_at ? :datetime : :string) unless column_exists?(:wk_payroll_runs, column)
    end
    add_column :wk_payroll_runs, :verified_by_user_id, :integer unless column_exists?(:wk_payroll_runs, :verified_by_user_id)
    unless column_exists?(:wk_payroll_runs, :cancel_reason)
      add_column :wk_payroll_runs, :cancel_reason, :string, :limit => 500
    end
    unless table_exists?(:wk_payroll_exports)
      create_table :wk_payroll_exports do |t|
        t.integer :period_id, :null => false
        t.string :adapter, :limit => 30, :null => false
        t.integer :revision, :default => 1
        t.integer :created_by_user_id
        t.timestamps
      end
      add_index :wk_payroll_exports, :period_id
    end
  end

  def down
    %i[verified_at verified_by_user_id cancel_reason].each do |column|
      remove_column :wk_payroll_runs, column if column_exists?(:wk_payroll_runs, column)
    end
    drop_table :wk_payroll_exports if table_exists?(:wk_payroll_exports)
  end
end
