class CreateWkLeaveApprovals < ActiveRecord::Migration[6.1]
  def change
    unless table_exists?(:wk_leave_approvals)
      create_table :wk_leave_approvals do |t|
        t.integer  :leave_req_id, null: false
        t.integer  :step_id
        t.integer  :position, null: false
        t.integer  :approver_user_id
        t.string   :state, default: 'waiting', null: false
        t.text     :comment
        t.datetime :decided_at
        t.datetime :escalated_at
        t.timestamps null: false
      end
      add_index :wk_leave_approvals, [:leave_req_id, :position], unique: true, name: 'idx_wk_leave_approvals_pos'
      add_index :wk_leave_approvals, :state
      add_index :wk_leave_approvals, :approver_user_id
    end
  end
end
