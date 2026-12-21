class EmployeeAssetTag < ActiveRecord::Migration[5.2]
  def up
    add_column :wk_employee_assets, :tag, :string, :limit => 60 unless column_exists?(:wk_employee_assets, :tag)
  end

  def down
    remove_column :wk_employee_assets, :tag if column_exists?(:wk_employee_assets, :tag)
  end
end
