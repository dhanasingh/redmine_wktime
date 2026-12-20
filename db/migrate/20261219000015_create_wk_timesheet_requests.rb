class CreateWkTimesheetRequests < ActiveRecord::Migration[5.2]
  def change
    add_column :wk_attendances, :note, :string, :limit => 255

    create_table :wk_timesheet_requests do |t|
      t.integer :user_id, :null => false
      t.date :from_date, :null => false
      t.date :to_date, :null => false
      t.string :state, :default => 'pending', :null => false
      t.datetime :requested_at
      t.datetime :decided_at
      t.integer :decided_by_user_id
      t.string :note, :limit => 255
      t.timestamps
    end
    add_index :wk_timesheet_requests, :user_id, :name => 'index_wk_timesheet_requests_on_user'
    add_index :wk_timesheet_requests, :state, :name => 'index_wk_timesheet_requests_on_state'
  end
end
