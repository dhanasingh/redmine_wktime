class AttendanceCorrectionWave11 < ActiveRecord::Migration[5.2]
  def up
    unless column_exists?(:wk_attendance_corrections, :correction_kind)
      add_column :wk_attendance_corrections, :correction_kind, :string, :default => 'add'
      add_column :wk_attendance_corrections, :hours, :decimal, :precision => 6, :scale => 2
    end
  end

  def down
    %i[correction_kind hours].each do |c|
      remove_column :wk_attendance_corrections, c if column_exists?(:wk_attendance_corrections, c)
    end
  end
end
