class TrainingPrerequisites < ActiveRecord::Migration[5.2]
  def up
    add_column :wk_trainings, :prerequisites, :string unless column_exists?(:wk_trainings, :prerequisites)
  end

  def down
    remove_column :wk_trainings, :prerequisites if column_exists?(:wk_trainings, :prerequisites)
  end
end
