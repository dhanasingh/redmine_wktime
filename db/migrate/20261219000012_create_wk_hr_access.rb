class CreateWkHrAccess < ActiveRecord::Migration[5.2]
  def change
    create_table :wk_hr_roles do |t|
      t.string :name, :null => false
      t.text :description
      t.text :permissions
      t.boolean :active, :default => true, :null => false
      t.integer :created_by_user_id
      t.timestamps
    end
    add_index :wk_hr_roles, :name, :unique => true, :name => 'index_wk_hr_roles_on_name'

    create_table :wk_hr_role_assignments do |t|
      t.integer :role_id, :null => false
      t.integer :user_id
      t.integer :group_id
      t.string :scope, :default => 'organization', :null => false
      t.date :valid_from
      t.date :valid_to
      t.integer :created_by_user_id
      t.timestamps
    end
    add_index :wk_hr_role_assignments, :role_id, :name => 'index_wk_hr_role_assignments_on_role'
    add_index :wk_hr_role_assignments, :user_id, :name => 'index_wk_hr_role_assignments_on_user'
  end
end
