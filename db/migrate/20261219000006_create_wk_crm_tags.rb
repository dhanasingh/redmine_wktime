class CreateWkCrmTags < ActiveRecord::Migration[5.2]
  def change
    create_table :wk_crm_tags do |t|
      t.string :name, :null => false
      t.integer :created_by_user_id
      t.timestamps
    end
    add_index :wk_crm_tags, :name, :unique => true, :name => 'index_wk_crm_tags_on_name'

    create_table :wk_crm_taggings do |t|
      t.integer :tag_id, :null => false
      t.string :taggable_type, :null => false
      t.integer :taggable_id, :null => false
      t.integer :created_by_user_id
      t.timestamps
    end
    add_index :wk_crm_taggings, [:tag_id, :taggable_type, :taggable_id], :unique => true,
              :name => 'index_wk_crm_taggings_on_tag_and_taggable'
    add_index :wk_crm_taggings, [:taggable_type, :taggable_id], :name => 'index_wk_crm_taggings_on_taggable'
  end
end
