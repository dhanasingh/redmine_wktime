class CreateWkHrAuditLogs < ActiveRecord::Migration[5.2]
  def change
    create_table :wk_hr_audit_logs do |t|
      t.datetime :occurred_at, :null => false
      t.integer :user_id
      t.string :action, :null => false
      t.integer :employee_id
      t.string :employee_number
      t.text :details
      t.timestamps
    end
    add_index :wk_hr_audit_logs, :occurred_at, :name => 'index_wk_hr_audit_logs_on_occurred_at'
    add_index :wk_hr_audit_logs, :action, :name => 'index_wk_hr_audit_logs_on_action'
    add_index :wk_hr_audit_logs, :employee_id, :name => 'index_wk_hr_audit_logs_on_employee_id'
  end
end
