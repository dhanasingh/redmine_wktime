class CreateWkLeaveLedgerEntries < ActiveRecord::Migration[6.1]
  def change
    unless table_exists?(:wk_leave_ledger_entries)
      create_table :wk_leave_ledger_entries do |t|
        t.integer  :user_id, null: false
        t.integer  :leave_type_id, null: false
        t.date     :entry_date, null: false
        t.string   :entry_type, null: false
        t.decimal  :days, :precision => 7, :scale => 2, :default => 0.0, null: false
        t.string   :note
        t.integer  :leave_request_id
        t.integer  :created_by_user_id
        t.timestamps null: false
      end
      add_index :wk_leave_ledger_entries, [:user_id, :leave_type_id, :entry_date], name: 'idx_wk_leave_ledger_lookup'
      add_index :wk_leave_ledger_entries, :leave_request_id
    end
  end
end
