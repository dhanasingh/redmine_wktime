class ExpenseClaimPayments < ActiveRecord::Migration[5.2]
  def up
    unless table_exists?(:wk_expense_payments)
      create_table :wk_expense_payments do |t|
        t.integer :report_id, :null => false
        t.decimal :amount, :precision => 12, :scale => 2, :default => 0, :null => false
        t.date :paid_on
        t.string :payment_method, :limit => 30
        t.string :reference, :limit => 100
        t.string :idempotency_key, :limit => 64
        t.integer :created_by_user_id
        t.timestamps
      end
      add_index :wk_expense_payments, :report_id
      add_index :wk_expense_payments, :idempotency_key, :unique => true
    end
    unless column_exists?(:wk_expense_reports, :cancel_reason)
      add_column :wk_expense_reports, :cancel_reason, :string, :limit => 500
      add_column :wk_expense_reports, :cancelled_at, :datetime
    end
  end

  def down
    drop_table :wk_expense_payments if table_exists?(:wk_expense_payments)
    remove_column :wk_expense_reports, :cancel_reason if column_exists?(:wk_expense_reports, :cancel_reason)
    remove_column :wk_expense_reports, :cancelled_at if column_exists?(:wk_expense_reports, :cancelled_at)
  end
end
