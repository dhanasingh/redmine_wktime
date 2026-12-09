class CreateWkTrainings < ActiveRecord::Migration[6.1]
  def change
    unless table_exists?(:wk_trainings)
      create_table :wk_trainings do |t|
        t.string  :name, null: false
        t.text    :description
        t.string  :category
        t.boolean :is_mandatory, default: false, null: false
        t.decimal :duration_hours, precision: 8, scale: 2
        t.boolean :active, default: true, null: false
        t.integer :created_by_user_id
        t.timestamps null: false
      end
      add_index :wk_trainings, :name
      add_index :wk_trainings, :active
    end

    unless table_exists?(:wk_training_assignments)
      create_table :wk_training_assignments do |t|
        t.integer :training_id, null: false
        t.integer :user_id, null: false
        t.string  :status, default: 'assigned', null: false
        t.date    :assigned_on
        t.date    :due_date
        t.date    :completed_on
        t.date    :expiry_date
        t.decimal :score, precision: 6, scale: 2
        t.text    :remarks
        t.integer :assigned_by_user_id
        t.timestamps null: false
      end
      add_index :wk_training_assignments, [:training_id, :user_id], unique: true, name: 'idx_wk_training_assign_user'
      add_index :wk_training_assignments, :status
      add_index :wk_training_assignments, :due_date
    end
  end
end
