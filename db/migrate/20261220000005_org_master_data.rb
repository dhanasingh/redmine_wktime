class OrgMasterData < ActiveRecord::Migration[5.2]
  def up
    add_column :wk_crm_enumerations, :code, :string unless column_exists?(:wk_crm_enumerations, :code)
    add_column :wk_crm_enumerations, :department_id, :integer unless column_exists?(:wk_crm_enumerations, :department_id)
    add_column :wk_crm_enumerations, :job_grade_id, :integer unless column_exists?(:wk_crm_enumerations, :job_grade_id)
    add_column :wk_locations, :code, :string unless column_exists?(:wk_locations, :code)
    add_column :wk_locations, :country_code, :string unless column_exists?(:wk_locations, :country_code)
    add_column :wk_locations, :time_zone, :string unless column_exists?(:wk_locations, :time_zone)
    add_column :wk_locations, :active, :boolean, :default => true, :null => false unless column_exists?(:wk_locations, :active)
  end

  def down
    remove_column :wk_crm_enumerations, :code if column_exists?(:wk_crm_enumerations, :code)
    remove_column :wk_crm_enumerations, :department_id if column_exists?(:wk_crm_enumerations, :department_id)
    remove_column :wk_crm_enumerations, :job_grade_id if column_exists?(:wk_crm_enumerations, :job_grade_id)
    remove_column :wk_locations, :code if column_exists?(:wk_locations, :code)
    remove_column :wk_locations, :country_code if column_exists?(:wk_locations, :country_code)
    remove_column :wk_locations, :time_zone if column_exists?(:wk_locations, :time_zone)
    remove_column :wk_locations, :active if column_exists?(:wk_locations, :active)
  end
end
