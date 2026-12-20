class CreateWkCrmRecentViews < ActiveRecord::Migration[5.2]
  def change
    create_table :wk_crm_recent_views do |t|
      t.integer :user_id, :null => false
      t.string :viewable_type, :null => false
      t.integer :viewable_id, :null => false
      t.datetime :viewed_at, :null => false
      t.timestamps
    end
    add_index :wk_crm_recent_views, [:user_id, :viewable_type, :viewable_id], :unique => true,
              :name => 'index_wk_crm_recent_views_on_user_and_viewable'
    add_index :wk_crm_recent_views, [:user_id, :viewed_at], :name => 'index_wk_crm_recent_views_on_user_and_viewed_at'
  end
end
