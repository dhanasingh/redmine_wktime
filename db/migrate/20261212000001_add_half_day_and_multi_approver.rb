class AddHalfDayAndMultiApprover < ActiveRecord::Migration[6.1]
  def change
    unless column_exists?(:wk_leave_reqs, :half_day)
      add_column :wk_leave_reqs, :half_day, :string
    end
    unless column_exists?(:wk_leave_approvals, :approver_user_ids)
      add_column :wk_leave_approvals, :approver_user_ids, :string
    end
    unless column_exists?(:wk_leave_approvals, :decision_rule)
      add_column :wk_leave_approvals, :decision_rule, :string, :default => 'any', :null => false
    end
    unless table_exists?(:wk_leave_approval_decisions)
      create_table :wk_leave_approval_decisions do |t|
        t.integer  :approval_id, null: false
        t.integer  :user_id, null: false
        t.string   :decision, null: false
        t.text     :comment
        t.datetime :decided_at, null: false
        t.timestamps null: false
      end
      add_index :wk_leave_approval_decisions, [:approval_id, :user_id], unique: true, name: 'idx_wk_leave_approval_decisions'
    end
  end
end
