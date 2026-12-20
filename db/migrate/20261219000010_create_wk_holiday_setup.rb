class CreateWkHolidaySetup < ActiveRecord::Migration[5.2]
  def change
    create_table :wk_holiday_groups do |t|
      t.string :name, :null => false
      t.string :code, :null => false
      t.text :description
      t.boolean :active, :default => true, :null => false
      t.integer :created_by_user_id
      t.timestamps
    end
    add_index :wk_holiday_groups, :code, :unique => true, :name => 'index_wk_holiday_groups_on_code'

    create_table :wk_holiday_group_members do |t|
      t.integer :holiday_group_id, :null => false
      t.integer :user_id, :null => false
      t.date :start_date
      t.date :end_date
      t.timestamps
    end
    add_index :wk_holiday_group_members, [:holiday_group_id, :user_id], :unique => true,
              :name => 'index_wk_holiday_group_members_on_group_and_user'

    create_table :wk_holiday_approvals do |t|
      t.integer :holiday_calendar_id
      t.string :title, :null => false
      t.date :holiday_date
      t.string :status, :default => 'pending', :null => false
      t.text :comment
      t.text :reason
      t.integer :requested_by_user_id
      t.integer :decided_by_user_id
      t.datetime :decided_at
      t.timestamps
    end
    add_index :wk_holiday_approvals, :status, :name => 'index_wk_holiday_approvals_on_status'

    create_table :wk_holiday_change_logs do |t|
      t.integer :holiday_calendar_id
      t.integer :user_id
      t.string :reason
      t.date :date_from
      t.date :date_to
      t.string :status, :default => 'queued', :null => false
      t.integer :attempts, :default => 0, :null => false
      t.datetime :queued_at
      t.timestamps
    end
    add_index :wk_holiday_change_logs, :status, :name => 'index_wk_holiday_change_logs_on_status'

    create_table :wk_holiday_recalculations do |t|
      t.integer :leave_request_id
      t.integer :user_id
      t.date :holiday_date
      t.string :status, :default => 'pending', :null => false
      t.integer :decided_by_user_id
      t.datetime :decided_at
      t.timestamps
    end
    add_index :wk_holiday_recalculations, :status, :name => 'index_wk_holiday_recalculations_on_status'
  end
end
