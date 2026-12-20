class PerformanceWave9 < ActiveRecord::Migration[5.2]
  def up
    unless column_exists?(:wk_performance_cycles, :kind)
      add_column :wk_performance_cycles, :description, :text
      add_column :wk_performance_cycles, :template_id, :integer
      add_column :wk_performance_cycles, :kind, :string, :default => 'annual'
      add_column :wk_performance_cycles, :self_due_on, :date
      add_column :wk_performance_cycles, :manager_due_on, :date
      add_column :wk_performance_cycles, :dept_head_due_on, :date
      add_column :wk_performance_cycles, :calibration_due_on, :date
      add_column :wk_performance_cycles, :final_due_on, :date
      add_column :wk_performance_cycles, :dept_head_review, :boolean, :default => false
      add_column :wk_performance_cycles, :require_final_approval, :boolean, :default => false
      add_column :wk_performance_cycles, :kpi_weight, :decimal, :precision => 8, :scale => 2, :default => 0
      add_column :wk_performance_cycles, :competency_weight, :decimal, :precision => 8, :scale => 2, :default => 100
      add_column :wk_performance_cycles, :score_cap, :decimal, :precision => 8, :scale => 2, :default => 1.2
      add_column :wk_performance_cycles, :score_rounding, :string, :default => 'nearest'
      add_column :wk_performance_cycles, :feedback_relations, :string
      add_column :wk_performance_cycles, :feedback_anonymity, :string, :default => 'employee'
      add_column :wk_performance_cycles, :feedback_min_responses, :integer, :default => 1
      add_column :wk_performance_cycles, :department_ids, :string
      add_column :wk_performance_cycles, :include_subdepartments, :boolean, :default => true
      add_column :wk_performance_cycles, :location_id, :integer
      add_column :wk_performance_cycles, :employment_type, :string
      add_column :wk_performance_cycles, :hired_before, :date
    end

    unless column_exists?(:wk_performance_plans, :manager_employee_id)
      add_column :wk_performance_plans, :manager_employee_id, :integer
      add_column :wk_performance_plans, :reason, :text
      add_column :wk_performance_plans, :start_on, :date
      add_column :wk_performance_plans, :end_on, :date
    end

    unless table_exists?(:wk_performance_plan_objectives)
      create_table :wk_performance_plan_objectives do |t|
        t.integer :plan_id, :null => false
        t.integer :position, :default => 0
        t.string :title
        t.text :success_criteria
        t.date :due_on
        t.timestamps
      end
      add_index :wk_performance_plan_objectives, :plan_id
    end
  end

  def down
    drop_table :wk_performance_plan_objectives if table_exists?(:wk_performance_plan_objectives)
    %i[manager_employee_id reason start_on end_on].each do |c|
      remove_column :wk_performance_plans, c if column_exists?(:wk_performance_plans, c)
    end
    return unless column_exists?(:wk_performance_cycles, :kind)
    %i[description template_id kind self_due_on manager_due_on dept_head_due_on calibration_due_on final_due_on
       dept_head_review require_final_approval kpi_weight competency_weight score_cap score_rounding
       feedback_relations feedback_anonymity feedback_min_responses department_ids include_subdepartments
       location_id employment_type hired_before].each do |c|
      remove_column :wk_performance_cycles, c if column_exists?(:wk_performance_cycles, c)
    end
  end
end
