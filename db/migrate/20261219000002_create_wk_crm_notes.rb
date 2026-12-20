class CreateWkCrmNotes < ActiveRecord::Migration[5.2]
  def change
    create_table :wk_crm_notes do |t|
      t.string :noteable_type, :null => false
      t.integer :noteable_id, :null => false
      t.integer :user_id, :null => false
      t.text :note, :null => false
      t.boolean :is_private, :default => false, :null => false
      t.timestamps
    end
    add_index :wk_crm_notes, [:noteable_type, :noteable_id], :name => 'index_wk_crm_notes_on_noteable'
    add_index :wk_crm_notes, :user_id
  end
end
