class AddOrgStructureToWkUsers < ActiveRecord::Migration[6.1]
  def change
    return unless table_exists?(:wk_users)

    add_column :wk_users, :position_id, :integer unless column_exists?(:wk_users, :position_id)
    add_column :wk_users, :job_grade_id, :integer unless column_exists?(:wk_users, :job_grade_id)
    add_column :wk_users, :cost_center_id, :integer unless column_exists?(:wk_users, :cost_center_id)

    add_index :wk_users, :position_id unless index_exists?(:wk_users, :position_id)
    add_index :wk_users, :job_grade_id unless index_exists?(:wk_users, :job_grade_id)
    add_index :wk_users, :cost_center_id unless index_exists?(:wk_users, :cost_center_id)
  end
end
