class CreateWave2Tables < ActiveRecord::Migration[6.1]
  def change
    unless table_exists?(:wk_attendance_policies)
      create_table :wk_attendance_policies do |t|
        t.string  :name, null: false
        t.integer :grace_minutes, default: 0
        t.boolean :require_approval, default: false, null: false
        t.integer :auto_close_hours
        t.string  :location_ids
        t.string  :status, default: 'active', null: false
        t.timestamps null: false
      end
    end

    unless table_exists?(:wk_attendance_corrections)
      create_table :wk_attendance_corrections do |t|
        t.integer  :user_id, null: false
        t.date     :work_on, null: false
        t.string   :clock_in
        t.string   :clock_out
        t.text     :reason
        t.string   :state, default: 'pending', null: false
        t.integer  :decided_by_user_id
        t.datetime :decided_at
        t.timestamps null: false
      end
      add_index :wk_attendance_corrections, [:user_id, :work_on]
      add_index :wk_attendance_corrections, :state
    end

    unless table_exists?(:wk_payroll_groups)
      create_table :wk_payroll_groups do |t|
        t.string  :name, null: false
        t.text    :description
        t.boolean :active, default: true, null: false
        t.timestamps null: false
      end
    end

    unless table_exists?(:wk_payroll_identifiers)
      create_table :wk_payroll_identifiers do |t|
        t.integer :user_id, null: false
        t.string  :kind, null: false
        t.string  :value, null: false
        t.string  :note
        t.timestamps null: false
      end
      add_index :wk_payroll_identifiers, [:user_id, :kind], unique: true, name: 'idx_wk_payroll_identifier'
    end

    unless table_exists?(:wk_payroll_periods)
      create_table :wk_payroll_periods do |t|
        t.string  :name, null: false
        t.date    :starts_on, null: false
        t.date    :ends_on, null: false
        t.string  :status, default: 'open', null: false
        t.timestamps null: false
      end
    end

    unless table_exists?(:wk_payroll_runs)
      create_table :wk_payroll_runs do |t|
        t.integer  :period_id, null: false
        t.string   :status, default: 'draft', null: false
        t.integer  :employee_count, default: 0
        t.decimal  :total_gross, :precision => 12, :scale => 2, :default => 0
        t.decimal  :total_net, :precision => 12, :scale => 2, :default => 0
        t.datetime :started_at
        t.datetime :completed_at
        t.timestamps null: false
      end
      add_index :wk_payroll_runs, :period_id
    end

    unless table_exists?(:wk_payslips)
      create_table :wk_payslips do |t|
        t.integer :user_id, null: false
        t.integer :payroll_run_id
        t.string  :period_name, null: false
        t.decimal :gross, :precision => 12, :scale => 2, :default => 0
        t.decimal :deductions, :precision => 12, :scale => 2, :default => 0
        t.decimal :net, :precision => 12, :scale => 2, :default => 0
        t.string  :status, default: 'draft', null: false
        t.date    :issued_on
        t.timestamps null: false
      end
      add_index :wk_payslips, [:user_id, :period_name]
    end

    unless table_exists?(:wk_payslip_templates)
      create_table :wk_payslip_templates do |t|
        t.string  :name, null: false
        t.text    :description
        t.text    :body
        t.boolean :active, default: true, null: false
        t.timestamps null: false
      end
    end

    unless table_exists?(:wk_payslip_countries)
      create_table :wk_payslip_countries do |t|
        t.string  :country, null: false
        t.string  :code, null: false
        t.text    :notes
        t.boolean :active, default: true, null: false
        t.timestamps null: false
      end
    end

    unless table_exists?(:wk_training_sessions)
      create_table :wk_training_sessions do |t|
        t.integer  :training_id, null: false
        t.datetime :starts_at, null: false
        t.datetime :ends_at
        t.string   :location
        t.integer  :capacity
        t.string   :status, default: 'scheduled', null: false
        t.timestamps null: false
      end
      add_index :wk_training_sessions, :training_id
    end

    unless table_exists?(:wk_onboarding_templates)
      create_table :wk_onboarding_templates do |t|
        t.string  :name, null: false
        t.text    :description
        t.text    :tasks
        t.boolean :active, default: true, null: false
        t.timestamps null: false
      end
    end

    unless table_exists?(:wk_holiday_calendars)
      create_table :wk_holiday_calendars do |t|
        t.string  :name, null: false
        t.integer :year, null: false
        t.string  :location_ids
        t.boolean :active, default: true, null: false
        t.timestamps null: false
      end
    end

    unless table_exists?(:wk_holiday_categories)
      create_table :wk_holiday_categories do |t|
        t.string  :name, null: false
        t.string  :code
        t.boolean :active, default: true, null: false
        t.timestamps null: false
      end
    end
  end
end
