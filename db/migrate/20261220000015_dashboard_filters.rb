class DashboardFilters < ActiveRecord::Migration[5.2]
  def up
    unless table_exists?(:wk_dashboard_filters)
      create_table :wk_dashboard_filters do |t|
        t.integer :user_id, :null => false
        t.string :dashboard, :null => false
        t.text :filters
        t.timestamps
      end
      add_index :wk_dashboard_filters, [:user_id, :dashboard], :unique => true
    end
  end

  def down
    drop_table :wk_dashboard_filters if table_exists?(:wk_dashboard_filters)
  end
end
