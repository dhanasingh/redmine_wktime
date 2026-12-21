class AccessGrantSubdepartments < ActiveRecord::Migration[5.2]
  def up
    add_column :wk_hr_role_assignments, :include_subdepartments, :boolean, :default => false, :null => false unless column_exists?(:wk_hr_role_assignments, :include_subdepartments)
  end

  def down
    remove_column :wk_hr_role_assignments, :include_subdepartments if column_exists?(:wk_hr_role_assignments, :include_subdepartments)
  end
end
