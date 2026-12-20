class CreateWkDashboardLayouts < ActiveRecord::Migration[5.2]
  def change
    create_table :wk_dashboard_layouts do |t|
      t.integer :user_id
      t.integer :role_id
      t.string :dashboard, :null => false
      t.text :layout
      t.timestamps
    end
    add_index :wk_dashboard_layouts, [:user_id, :dashboard], :unique => true,
              :name => 'index_wk_dashboard_layouts_on_user_dashboard'
    add_index :wk_dashboard_layouts, [:role_id, :dashboard], :unique => true,
              :name => 'index_wk_dashboard_layouts_on_role_dashboard'
    add_column :wk_hr_roles, :default_dashboard, :string
  end
end
