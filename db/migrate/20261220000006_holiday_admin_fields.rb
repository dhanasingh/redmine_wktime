class HolidayAdminFields < ActiveRecord::Migration[5.2]
  def up
    %w[color default_audience sort_order description].each do |col|
      add_column :wk_holiday_categories, col.to_sym, :string unless column_exists?(:wk_holiday_categories, col)
    end
    %w[day_off not_counted_as_leave chosen_by_employees].each do |col|
      unless column_exists?(:wk_holiday_categories, col)
        add_column :wk_holiday_categories, col.to_sym, :boolean, :default => false, :null => false
      end
    end
    %w[code country_code region_code description managed_by].each do |col|
      add_column :wk_holiday_calendars, col.to_sym, :string unless column_exists?(:wk_holiday_calendars, col)
    end
    unless column_exists?(:wk_holiday_calendars, :optional_holidays_per_year)
      add_column :wk_holiday_calendars, :optional_holidays_per_year, :integer
    end
    add_column :wk_holiday_calendars, :selection_deadline, :date unless column_exists?(:wk_holiday_calendars, :selection_deadline)
  end

  def down
    %w[color default_audience sort_order description day_off not_counted_as_leave chosen_by_employees].each do |col|
      remove_column :wk_holiday_categories, col.to_sym if column_exists?(:wk_holiday_categories, col)
    end
    %w[code country_code region_code description managed_by optional_holidays_per_year selection_deadline].each do |col|
      remove_column :wk_holiday_calendars, col.to_sym if column_exists?(:wk_holiday_calendars, col)
    end
  end
end
