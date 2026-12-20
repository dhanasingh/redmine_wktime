class HolidayRecurrenceDefault < ActiveRecord::Migration[5.2]
  def up
    change_column_default :wk_public_holidays, :recurrence, 'fixed_date'
    execute "UPDATE wk_public_holidays SET recurrence = 'fixed_date' WHERE recurrence IS NULL OR recurrence = 'one_time'"
  end

  def down
    change_column_default :wk_public_holidays, :recurrence, 'one_time'
  end
end
