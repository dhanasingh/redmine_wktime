class CodeIndexes < ActiveRecord::Migration[5.2]
  def up
    add_index :wk_compensation_components, :code, :name => 'index_wk_compensation_components_on_code' unless index_exists?(:wk_compensation_components, :code)
    add_index :wk_attendance_policies, :code, :name => 'index_wk_attendance_policies_on_code' unless index_exists?(:wk_attendance_policies, :code)
  end

  def down
    remove_index :wk_compensation_components, :name => 'index_wk_compensation_components_on_code' if index_exists?(:wk_compensation_components, :name => 'index_wk_compensation_components_on_code')
    remove_index :wk_attendance_policies, :name => 'index_wk_attendance_policies_on_code' if index_exists?(:wk_attendance_policies, :name => 'index_wk_attendance_policies_on_code')
  end
end
