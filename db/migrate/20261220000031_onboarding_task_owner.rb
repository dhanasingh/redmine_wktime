class OnboardingTaskOwner < ActiveRecord::Migration[5.2]
  def up
    add_column :wk_onboarding_tasks, :owner, :string unless column_exists?(:wk_onboarding_tasks, :owner)
  end

  def down
    remove_column :wk_onboarding_tasks, :owner if column_exists?(:wk_onboarding_tasks, :owner)
  end
end
