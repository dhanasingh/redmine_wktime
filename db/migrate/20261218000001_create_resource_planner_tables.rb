class CreateResourcePlannerTables < ActiveRecord::Migration[7.0]
  def up
    unless table_exists?(:wk_resource_bookings)
      create_table :wk_resource_bookings do |t|
        t.string :item_type, :null => false, :default => 'meeting'
        t.string :title, :null => false
        t.integer :user_id, :null => false
        t.integer :project_id
        t.integer :issue_id
        t.datetime :start_at, :null => false
        t.datetime :end_at, :null => false
        t.text :note
        t.integer :created_by_user_id
        t.timestamps
      end
      add_index :wk_resource_bookings, :user_id, :name => 'idx_wk_resource_bookings_user'
      add_index :wk_resource_bookings, [:start_at, :end_at], :name => 'idx_wk_resource_bookings_range'
      add_index :wk_resource_bookings, :project_id, :name => 'idx_wk_resource_bookings_project'
    end

    unless table_exists?(:wk_planner_dashboard_widgets)
      create_table :wk_planner_dashboard_widgets do |t|
        t.integer :user_id, :null => false
        t.string :widget_key, :null => false
        t.integer :position, :default => 0
        t.timestamps
      end
      add_index :wk_planner_dashboard_widgets, [:user_id, :widget_key], :name => 'idx_wk_planner_dashboard_widgets_unique', :unique => true
    end
  end

  def down
    drop_table :wk_planner_dashboard_widgets if table_exists?(:wk_planner_dashboard_widgets)
    drop_table :wk_resource_bookings if table_exists?(:wk_resource_bookings)
  end
end
