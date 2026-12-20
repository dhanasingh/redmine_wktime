class EmployeeWave11 < ActiveRecord::Migration[5.2]
  def up
    unless column_exists?(:wk_users, :termination_reason_code)
      add_column :wk_users, :termination_reason_code, :string
      add_column :wk_users, :termination_note, :text
      add_column :wk_users, :employment_status, :string, :default => 'active'
    end
  end

  def down
    %i[termination_reason_code termination_note employment_status].each do |c|
      remove_column :wk_users, c if column_exists?(:wk_users, c)
    end
  end
end
