class CreateWkLeaveDelegations < ActiveRecord::Migration[6.1]
  def change
    unless table_exists?(:wk_leave_delegations)
      create_table :wk_leave_delegations do |t|
        t.integer  :approver_id, null: false
        t.integer  :deputy_id, null: false
        t.date     :starts_on, null: false
        t.date     :ends_on, null: false
        t.string   :scope, default: 'all', null: false
        t.text     :reason
        t.integer  :created_by_user_id
        t.timestamps null: false
      end
      add_index :wk_leave_delegations, [:approver_id, :starts_on, :ends_on], name: 'idx_wk_leave_delegations_window'
      add_index :wk_leave_delegations, :deputy_id
    end
  end
end
