class AddRecurringBudgetToWkProjects < ActiveRecord::Migration[6.1]
  def change
    return unless table_exists?(:wk_projects)

    add_column :wk_projects, :recurring_budget, :float unless column_exists?(:wk_projects, :recurring_budget)
    add_column :wk_projects, :budget_alert_percent, :integer, default: 80 unless column_exists?(:wk_projects, :budget_alert_percent)
  end
end
