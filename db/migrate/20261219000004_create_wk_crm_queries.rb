class CreateWkCrmQueries < ActiveRecord::Migration[5.2]
  def change
    create_table :wk_crm_queries do |t|
      t.integer :user_id, :null => false
      t.string :target, :null => false
      t.string :name, :null => false
      t.text :filters
      t.boolean :is_shared, :default => false, :null => false
      t.timestamps
    end
    add_index :wk_crm_queries, [:user_id, :target], :name => 'index_wk_crm_queries_on_user_target'
    add_index :wk_crm_queries, :target
  end
end
