class AddTargetValueToHolidayAndTrainingRules < ActiveRecord::Migration[7.0]
  # Employment types are strings, not ids, so the target of a holiday assignment
  # or a training requirement rule needs a text column next to target_id.
  def up
    add_column :wk_holiday_assignments, :target_value, :string unless column_exists?(:wk_holiday_assignments, :target_value)
    add_column :wk_training_requirement_rules, :target_value, :string unless column_exists?(:wk_training_requirement_rules, :target_value)
  end

  def down
    remove_column :wk_holiday_assignments, :target_value if column_exists?(:wk_holiday_assignments, :target_value)
    remove_column :wk_training_requirement_rules, :target_value if column_exists?(:wk_training_requirement_rules, :target_value)
  end
end
