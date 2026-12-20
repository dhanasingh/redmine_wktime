class OrgWave10 < ActiveRecord::Migration[5.2]
  def up
    unless column_exists?(:wk_crm_enumerations, :kind)
      add_column :wk_crm_enumerations, :kind, :string
      add_column :wk_crm_enumerations, :head_employee_id, :integer
      add_column :wk_crm_enumerations, :cost_center_id, :integer
      add_column :wk_crm_enumerations, :rank, :integer
    end
    add_column :wk_locations, :address, :text unless column_exists?(:wk_locations, :address)
  end

  def down
    %i[kind head_employee_id cost_center_id rank].each do |c|
      remove_column :wk_crm_enumerations, c if column_exists?(:wk_crm_enumerations, c)
    end
    remove_column :wk_locations, :address if column_exists?(:wk_locations, :address)
  end
end
