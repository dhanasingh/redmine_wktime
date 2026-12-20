class CreateWkCrmProjectSettings < ActiveRecord::Migration[5.2]
  def change
    create_table :wk_crm_project_settings do |t|
      t.integer :project_id, :null => false
      t.string :name, :null => false
      t.string :value
      t.timestamps
    end
    add_index :wk_crm_project_settings, [:project_id, :name], :unique => true,
              :name => 'index_wk_crm_project_settings_on_project_and_name'
  end
end
