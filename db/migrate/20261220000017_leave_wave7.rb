class LeaveWave7 < ActiveRecord::Migration[5.2]
  def up
    add_column :wk_leave_reqs, :end_portion, :string unless column_exists?(:wk_leave_reqs, :end_portion)
  end

  def down
    remove_column :wk_leave_reqs, :end_portion if column_exists?(:wk_leave_reqs, :end_portion)
  end
end
