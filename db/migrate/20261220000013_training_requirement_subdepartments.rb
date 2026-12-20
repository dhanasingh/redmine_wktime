class TrainingRequirementSubdepartments < ActiveRecord::Migration[5.2]
  def up
    add_column :wk_training_requirement_rules, :include_subdepartments, :boolean, :default => false unless column_exists?(:wk_training_requirement_rules, :include_subdepartments)
  end

  def down
    remove_column :wk_training_requirement_rules, :include_subdepartments if column_exists?(:wk_training_requirement_rules, :include_subdepartments)
  end
end
