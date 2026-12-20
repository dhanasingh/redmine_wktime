class CreatePhase1Tables < ActiveRecord::Migration[7.0]
  def up
    unless table_exists?(:wk_employee_qualifications)
      create_table :wk_employee_qualifications do |t|
        t.integer :user_id, :null => false
        t.string :name, :null => false
        t.string :kind, :default => 'certification'
        t.string :institution
        t.string :field_of_study
        t.string :level
        t.string :grade
        t.string :registration_number
        t.date :issued_on
        t.date :expires_on
        t.text :notes
        t.integer :verified_by_user_id
        t.date :verified_on
        t.integer :created_by_user_id
        t.timestamps
      end
      add_index :wk_employee_qualifications, :user_id, :name => 'idx_wk_emp_qualifications_user'
      add_index :wk_employee_qualifications, :expires_on, :name => 'idx_wk_emp_qualifications_expiry'
    end

    unless table_exists?(:wk_employment_changes)
      create_table :wk_employment_changes do |t|
        t.integer :user_id, :null => false
        t.date :effective_from, :null => false
        t.string :field_name, :null => false
        t.string :old_value
        t.string :new_value
        t.string :reason
        t.text :note
        t.integer :created_by_user_id
        t.timestamps
      end
      add_index :wk_employment_changes, [:user_id, :effective_from], :name => 'idx_wk_employment_changes_user_date'
    end

    unless table_exists?(:wk_employee_work_calendars)
      create_table :wk_employee_work_calendars do |t|
        t.integer :user_id, :null => false
        t.integer :leave_calendar_id, :null => false
        t.date :effective_from
        t.date :effective_to
        t.integer :created_by_user_id
        t.timestamps
      end
      add_index :wk_employee_work_calendars, :user_id, :name => 'idx_wk_emp_work_calendars_user'
    end

    unless table_exists?(:wk_holiday_assignments)
      create_table :wk_holiday_assignments do |t|
        t.integer :holiday_calendar_id, :null => false
        t.string :target_kind, :null => false, :default => 'global'
        t.integer :target_id
        t.boolean :active, :default => true
        t.integer :created_by_user_id
        t.timestamps
      end
      add_index :wk_holiday_assignments, :holiday_calendar_id, :name => 'idx_wk_holiday_assignments_calendar'
      add_index :wk_holiday_assignments, [:target_kind, :target_id], :name => 'idx_wk_holiday_assignments_target'
    end

    unless table_exists?(:wk_holiday_overrides)
      create_table :wk_holiday_overrides do |t|
        t.integer :user_id, :null => false
        t.date :override_date, :null => false
        t.string :state, :null => false, :default => 'holiday'
        t.string :note
        t.integer :created_by_user_id
        t.timestamps
      end
      add_index :wk_holiday_overrides, [:user_id, :override_date], :name => 'idx_wk_holiday_overrides_user_date', :unique => true
    end

    unless table_exists?(:wk_holiday_selections)
      create_table :wk_holiday_selections do |t|
        t.integer :user_id, :null => false
        t.integer :holiday_id, :null => false
        t.integer :year, :null => false
        t.string :state, :null => false, :default => 'selected'
        t.string :note
        t.integer :created_by_user_id
        t.timestamps
      end
      add_index :wk_holiday_selections, [:user_id, :holiday_id, :year], :name => 'idx_wk_holiday_selections_unique', :unique => true
    end

    unless table_exists?(:wk_training_requirement_rules)
      create_table :wk_training_requirement_rules do |t|
        t.string :name, :null => false
        t.integer :training_id, :null => false
        t.string :target_kind, :default => 'global'
        t.string :target_ids
        t.string :employment_type
        t.string :due_kind, :default => 'none'
        t.integer :due_days
        t.date :due_on
        t.boolean :recurring, :default => false
        t.boolean :active, :default => true
        t.integer :created_by_user_id
        t.timestamps
      end
      add_index :wk_training_requirement_rules, :training_id, :name => 'idx_wk_training_requirement_rules_training'
    end

    add_column :wk_public_holidays, :is_optional, :boolean, :default => false unless column_exists?(:wk_public_holidays, :is_optional)
  end

  def down
    %w[wk_employee_qualifications wk_employment_changes wk_employee_work_calendars wk_holiday_assignments
       wk_holiday_overrides wk_holiday_selections wk_training_requirement_rules].each do |table|
      drop_table table if table_exists?(table)
    end
    remove_column :wk_public_holidays, :is_optional if column_exists?(:wk_public_holidays, :is_optional)
  end
end
