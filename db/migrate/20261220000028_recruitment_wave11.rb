class RecruitmentWave11 < ActiveRecord::Migration[5.2]
  def up
    unless column_exists?(:wk_recruitment_applications, :note)
      add_column :wk_recruitment_applications, :note, :string
      add_column :wk_recruitment_applications, :rejection_note, :string
    end
    unless column_exists?(:wk_recruitment_interviews, :interview_kind)
      add_column :wk_recruitment_interviews, :interview_kind, :string
      add_column :wk_recruitment_interviews, :meeting_place, :string
      add_column :wk_recruitment_interviews, :interviewer_ids, :string
    end
    unless table_exists?(:wk_recruitment_offers)
      create_table :wk_recruitment_offers do |t|
        t.integer :application_id, :null => false
        t.date :proposed_start_on
        t.integer :position_id
        t.text :notes
        t.string :status, :default => 'draft'
        t.timestamps
      end
      add_index :wk_recruitment_offers, :application_id
    end
  end

  def down
    %i[note rejection_note].each do |c|
      remove_column :wk_recruitment_applications, c if column_exists?(:wk_recruitment_applications, c)
    end
    %i[interview_kind meeting_place interviewer_ids].each do |c|
      remove_column :wk_recruitment_interviews, c if column_exists?(:wk_recruitment_interviews, c)
    end
    drop_table :wk_recruitment_offers if table_exists?(:wk_recruitment_offers)
  end
end
