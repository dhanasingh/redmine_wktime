class ExpenseWave7 < ActiveRecord::Migration[5.2]
  def up
    add_column :wk_expense_categories, :receipt_above, :decimal, :precision => 12, :scale => 2 unless column_exists?(:wk_expense_categories, :receipt_above)

    add_column :wk_expense_policies, :allowed_currencies, :string unless column_exists?(:wk_expense_policies, :allowed_currencies)
    add_column :wk_expense_policies, :mileage_rate, :decimal, :precision => 12, :scale => 6 unless column_exists?(:wk_expense_policies, :mileage_rate)
    add_column :wk_expense_policies, :mileage_unit, :string unless column_exists?(:wk_expense_policies, :mileage_unit)
    add_column :wk_expense_policies, :include_subdepartments, :boolean, :default => false unless column_exists?(:wk_expense_policies, :include_subdepartments)

    add_column :wk_expense_reports, :revision, :integer, :default => 1 unless column_exists?(:wk_expense_reports, :revision)
    add_column :wk_expense_reports, :submitted_at, :datetime unless column_exists?(:wk_expense_reports, :submitted_at)
    add_column :wk_expense_reports, :paid_total, :decimal, :precision => 12, :scale => 2, :default => 0 unless column_exists?(:wk_expense_reports, :paid_total)

    add_column :wk_expense_claim_lines, :merchant, :string unless column_exists?(:wk_expense_claim_lines, :merchant)
    add_column :wk_expense_claim_lines, :project_id, :integer unless column_exists?(:wk_expense_claim_lines, :project_id)
    add_column :wk_expense_claim_lines, :amount_eur, :decimal, :precision => 12, :scale => 2 unless column_exists?(:wk_expense_claim_lines, :amount_eur)
    add_column :wk_expense_claim_lines, :receipts, :text unless column_exists?(:wk_expense_claim_lines, :receipts)

    unless table_exists?(:wk_expense_policy_rules)
      create_table :wk_expense_policy_rules do |t|
        t.integer :policy_id, :null => false
        t.integer :category_id
        t.decimal :per_item_limit, :precision => 12, :scale => 2
        t.decimal :per_day_limit, :precision => 12, :scale => 2
        t.decimal :per_month_limit, :precision => 12, :scale => 2
        t.decimal :receipt_above, :precision => 12, :scale => 2
        t.decimal :per_diem_rate, :precision => 12, :scale => 2
        t.string :per_diem_country
        t.string :enforcement, :default => 'warn'
        t.timestamps
      end
      add_index :wk_expense_policy_rules, :policy_id
    end

    unless table_exists?(:wk_expense_rates)
      create_table :wk_expense_rates do |t|
        t.string :currency, :null => false
        t.decimal :rate, :precision => 14, :scale => 6, :null => false
        t.date :effective_on, :null => false
        t.string :source
        t.timestamps
      end
      add_index :wk_expense_rates, [:currency, :effective_on]
    end
  end

  def down
    %i[receipt_above].each { |c| remove_column :wk_expense_categories, c if column_exists?(:wk_expense_categories, c) }
    %i[allowed_currencies mileage_rate mileage_unit include_subdepartments].each do |c|
      remove_column :wk_expense_policies, c if column_exists?(:wk_expense_policies, c)
    end
    %i[revision submitted_at paid_total].each { |c| remove_column :wk_expense_reports, c if column_exists?(:wk_expense_reports, c) }
    %i[merchant project_id amount_eur receipts].each { |c| remove_column :wk_expense_claim_lines, c if column_exists?(:wk_expense_claim_lines, c) }
    drop_table :wk_expense_policy_rules if table_exists?(:wk_expense_policy_rules)
    drop_table :wk_expense_rates if table_exists?(:wk_expense_rates)
  end
end
