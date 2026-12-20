class CreateLeaveAdminTables < ActiveRecord::Migration[6.1]
  def change
    unless table_exists?(:wk_leave_type_settings)
      create_table :wk_leave_type_settings do |t|
        t.integer  :issue_id, null: false
        t.string   :code
        t.string   :color
        t.integer  :min_notice_days, default: 0
        t.integer  :max_consecutive_days
        t.integer  :sort_order, default: 0
        t.string   :status, default: 'active', null: false
        t.boolean  :is_paid, default: true, null: false
        t.boolean  :tracks_balance, default: true, null: false
        t.boolean  :allow_half_day, default: false, null: false
        t.boolean  :sensitive, default: false, null: false
        t.boolean  :requires_reason, default: false, null: false
        t.boolean  :count_non_working_days, default: false, null: false
        t.boolean  :allow_self_cancel_approved, default: false, null: false
        t.timestamps null: false
      end
      add_index :wk_leave_type_settings, :issue_id, unique: true
    end

    unless table_exists?(:wk_leave_policies)
      create_table :wk_leave_policies do |t|
        t.string   :name, null: false
        t.integer  :leave_type_id
        t.date     :effective_from
        t.date     :effective_to
        t.integer  :priority, default: 0
        t.decimal  :entitlement_days, :precision => 6, :scale => 2
        t.string   :accrual_method, default: 'annual', null: false
        t.string   :proration, default: 'none', null: false
        t.integer  :year_start_month, default: 1
        t.decimal  :carry_forward_max, :precision => 6, :scale => 2
        t.integer  :carry_forward_expiry_months
        t.decimal  :max_balance, :precision => 6, :scale => 2
        t.boolean  :allow_negative, default: false, null: false
        t.decimal  :negative_limit, :precision => 6, :scale => 2
        t.string   :employment_types
        t.string   :location_ids
        t.string   :department_ids
        t.integer  :min_service_days
        t.integer  :created_by_user_id
        t.timestamps null: false
      end
      add_index :wk_leave_policies, :leave_type_id
      add_index :wk_leave_policies, :priority
    end

    unless table_exists?(:wk_leave_flows)
      create_table :wk_leave_flows do |t|
        t.string   :name, null: false
        t.string   :purpose, default: 'request', null: false
        t.integer  :priority, default: 0
        t.string   :status, default: 'active', null: false
        t.string   :leave_type_ids
        t.integer  :min_days
        t.boolean  :allow_self_approval, default: false, null: false
        t.timestamps null: false
      end
    end

    unless table_exists?(:wk_leave_flow_steps)
      create_table :wk_leave_flow_steps do |t|
        t.integer :flow_id, null: false
        t.integer :position, null: false
        t.string  :approver_kind, default: 'manager', null: false
        t.integer :role_id
        t.integer :user_id
        t.string  :decision_rule, default: 'any', null: false
        t.integer :escalate_after_hours
        t.string  :escalate_to_kind
        t.integer :escalate_role_id
        t.integer :escalate_user_id
        t.timestamps null: false
      end
      add_index :wk_leave_flow_steps, [:flow_id, :position], unique: true, name: 'idx_wk_leave_flow_steps_pos'
    end

    unless table_exists?(:wk_leave_calendars)
      create_table :wk_leave_calendars do |t|
        t.string   :name, null: false
        t.decimal  :hours_per_day, :precision => 5, :scale => 2, :default => 8.0
        t.string   :working_days, default: '1,2,3,4,5', null: false
        t.string   :location_ids
        t.boolean  :active, default: true, null: false
        t.timestamps null: false
      end
    end
  end
end
