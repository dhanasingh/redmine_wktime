class CreateWkRecruitmentInterviews < ActiveRecord::Migration[5.2]
  def change
    create_table :wk_recruitment_interviews do |t|
      t.integer :application_id
      t.datetime :scheduled_at
      t.integer :duration_minutes, :default => 60
      t.string :mode
      t.string :location
      t.string :interviewer
      t.string :status, :default => 'scheduled'
      t.text :notes
      t.timestamps
    end
    add_index :wk_recruitment_interviews, :application_id
    add_index :wk_recruitment_interviews, :scheduled_at
  end
end
