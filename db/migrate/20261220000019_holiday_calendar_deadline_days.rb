class HolidayCalendarDeadlineDays < ActiveRecord::Migration[5.2]
  def up
    unless column_exists?(:wk_holiday_calendars, :selection_deadline_days)
      add_column :wk_holiday_calendars, :selection_deadline_days, :integer
    end
  end

  def down
    remove_column :wk_holiday_calendars, :selection_deadline_days if column_exists?(:wk_holiday_calendars, :selection_deadline_days)
  end
end
