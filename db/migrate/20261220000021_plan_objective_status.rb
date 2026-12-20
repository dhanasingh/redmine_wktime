class PlanObjectiveStatus < ActiveRecord::Migration[5.2]
  def up
    unless column_exists?(:wk_performance_plan_objectives, :status)
      add_column :wk_performance_plan_objectives, :status, :string, :default => 'open'
    end
    unless column_exists?(:wk_performance_plans, :outcome)
      add_column :wk_performance_plans, :outcome, :string
      add_column :wk_performance_plans, :close_note, :text
      add_column :wk_performance_plans, :extend_note, :text
    end
    unless table_exists?(:wk_performance_plan_checkpoints)
      create_table :wk_performance_plan_checkpoints do |t|
        t.integer :plan_id, :null => false
        t.date :review_on
        t.text :note
        t.timestamps
      end
      add_index :wk_performance_plan_checkpoints, :plan_id
    end
  end

  def down
    drop_table :wk_performance_plan_checkpoints if table_exists?(:wk_performance_plan_checkpoints)
    %i[outcome close_note extend_note].each { |c| remove_column :wk_performance_plans, c if column_exists?(:wk_performance_plans, c) }
    remove_column :wk_performance_plan_objectives, :status if column_exists?(:wk_performance_plan_objectives, :status)
  end
end
