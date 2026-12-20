class AttendancePolicyWave11 < ActiveRecord::Migration[5.2]
  def up
    unless column_exists?(:wk_attendance_policies, :code)
      add_column :wk_attendance_policies, :code, :string
      add_column :wk_attendance_policies, :break_after_hours, :decimal, :precision => 6, :scale => 2
      add_column :wk_attendance_policies, :break_minutes, :integer, :default => 0
      add_column :wk_attendance_policies, :web_clock, :boolean, :default => true
      add_column :wk_attendance_policies, :period_approval, :boolean, :default => true
      add_column :wk_attendance_policies, :description, :text
    end
  end

  def down
    %i[code break_after_hours break_minutes web_clock period_approval description].each do |c|
      remove_column :wk_attendance_policies, c if column_exists?(:wk_attendance_policies, c)
    end
  end
end
