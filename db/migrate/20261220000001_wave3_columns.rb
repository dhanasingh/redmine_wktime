class Wave3Columns < ActiveRecord::Migration[5.2]
  def change
    add_column :wk_attendance_policies, :timesheet_period, :string
    add_column :wk_attendance_policies, :round_to_minutes, :integer
    add_column :wk_attendance_policies, :overtime_after_hours, :decimal, :precision => 6, :scale => 2
    add_column :wk_attendance_policies, :redmine_time_entries, :boolean, :default => false, :null => false
    add_column :wk_payslips, :reference, :string
    add_column :wk_payslips, :company, :string
    add_column :wk_payslips, :payment_date, :date
    add_column :wk_hr_role_assignments, :scope_id, :integer
    create_table :wk_attendance_policy_assignments do |t|
      t.integer :policy_id, :null => false
      t.string :target_kind, :default => 'organization', :null => false
      t.integer :target_id
      t.date :effective_from
      t.date :effective_to
      t.boolean :active, :default => true, :null => false
      t.timestamps
    end
    create_table :wk_saved_views do |t|
      t.integer :user_id, :null => false
      t.string :view_key, :null => false
      t.string :name, :null => false
      t.boolean :shared, :default => false, :null => false
      t.text :params_json
      t.timestamps
    end
  end
end
