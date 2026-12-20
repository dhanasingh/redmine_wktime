class HolidayWave8 < ActiveRecord::Migration[5.2]
  def up
    add_column :wk_holiday_categories, :needs_approval, :boolean, :default => false unless column_exists?(:wk_holiday_categories, :needs_approval)
    add_column :wk_holiday_categories, :compensatory, :boolean, :default => false unless column_exists?(:wk_holiday_categories, :compensatory)

    add_column :wk_holiday_calendars, :working_days, :string unless column_exists?(:wk_holiday_calendars, :working_days)

    unless column_exists?(:wk_public_holidays, :calendar_id)
      add_column :wk_public_holidays, :calendar_id, :integer
      add_column :wk_public_holidays, :category_id, :integer
      add_column :wk_public_holidays, :recurrence, :string, :default => 'one_time'
      add_column :wk_public_holidays, :month, :integer
      add_column :wk_public_holidays, :day_of_month, :integer
      add_column :wk_public_holidays, :weekday, :integer
      add_column :wk_public_holidays, :which_week, :integer
      add_column :wk_public_holidays, :days, :integer, :default => 1
      add_column :wk_public_holidays, :first_year, :integer
      add_column :wk_public_holidays, :last_year, :integer
      add_column :wk_public_holidays, :length, :string, :default => 'full'
      add_column :wk_public_holidays, :free_day_rule, :string
      add_column :wk_public_holidays, :day_rule, :string
      add_column :wk_public_holidays, :audience, :string, :default => 'everyone'
      add_column :wk_public_holidays, :audience_department_ids, :string
      add_column :wk_public_holidays, :audience_location_ids, :string
      add_column :wk_public_holidays, :audience_employment_types, :string
      add_column :wk_public_holidays, :audience_group_ids, :string
      add_column :wk_public_holidays, :status, :string, :default => 'published'
      add_column :wk_public_holidays, :publish_at, :datetime
      add_column :wk_public_holidays, :published_at, :datetime
      add_column :wk_public_holidays, :revision, :integer, :default => 1
    end

    unless table_exists?(:wk_holiday_occurrences)
      create_table :wk_holiday_occurrences do |t|
        t.integer :holiday_id, :null => false
        t.integer :year
        t.date :start_on
        t.date :end_on
        t.string :name
        t.string :status, :default => 'active'
        t.timestamps
      end
      add_index :wk_holiday_occurrences, :holiday_id
    end

    add_column :wk_holiday_assignments, :assignment_role, :string, :default => 'primary' unless column_exists?(:wk_holiday_assignments, :assignment_role)
    add_column :wk_holiday_assignments, :effective_from, :date unless column_exists?(:wk_holiday_assignments, :effective_from)
    add_column :wk_holiday_assignments, :effective_to, :date unless column_exists?(:wk_holiday_assignments, :effective_to)
  end

  def down
    %i[needs_approval compensatory].each { |c| remove_column :wk_holiday_categories, c if column_exists?(:wk_holiday_categories, c) }
    remove_column :wk_holiday_calendars, :working_days if column_exists?(:wk_holiday_calendars, :working_days)
    drop_table :wk_holiday_occurrences if table_exists?(:wk_holiday_occurrences)
    %i[assignment_role effective_from effective_to].each do |c|
      remove_column :wk_holiday_assignments, c if column_exists?(:wk_holiday_assignments, c)
    end
  end
end
