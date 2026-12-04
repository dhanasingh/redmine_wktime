class CreateWkOnboardingTasks < ActiveRecord::Migration[6.1]
  def change
    return if table_exists?(:wk_onboarding_tasks)

    create_table :wk_onboarding_tasks do |t|
      t.integer :user_id, null: false
      t.string  :name, null: false
      t.string  :category
      t.string  :status, default: 'pending', null: false
      t.date    :due_date
      t.date    :completed_on
      t.integer :position
      t.text    :notes
      t.integer :created_by_user_id
      t.timestamps null: false
    end
    add_index :wk_onboarding_tasks, [:user_id, :position], name: 'idx_wk_onboarding_user_pos'
    add_index :wk_onboarding_tasks, :status
  end
end
