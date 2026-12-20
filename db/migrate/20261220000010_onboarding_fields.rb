class OnboardingFields < ActiveRecord::Migration[5.2]
  def up
    %w[departments locations employment_type].each do |col|
      add_column :wk_onboarding_templates, col.to_sym, :string unless column_exists?(:wk_onboarding_templates, col)
    end
    add_column :wk_onboarding_tasks, :comment, :text unless column_exists?(:wk_onboarding_tasks, :comment)
    add_column :wk_onboarding_tasks, :skip_reason, :string unless column_exists?(:wk_onboarding_tasks, :skip_reason)
  end

  def down
    %w[departments locations employment_type].each do |col|
      remove_column :wk_onboarding_templates, col.to_sym if column_exists?(:wk_onboarding_templates, col)
    end
    remove_column :wk_onboarding_tasks, :comment if column_exists?(:wk_onboarding_tasks, :comment)
    remove_column :wk_onboarding_tasks, :skip_reason if column_exists?(:wk_onboarding_tasks, :skip_reason)
  end
end
