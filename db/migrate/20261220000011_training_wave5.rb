class TrainingWave5 < ActiveRecord::Migration[5.2]
  def up
    add_column :wk_trainings, :code, :string unless column_exists?(:wk_trainings, :code)
    add_column :wk_trainings, :delivery, :string unless column_exists?(:wk_trainings, :delivery)
    add_column :wk_trainings, :provider, :string unless column_exists?(:wk_trainings, :provider)
    add_column :wk_trainings, :valid_months, :integer unless column_exists?(:wk_trainings, :valid_months)
    add_column :wk_trainings, :approval_required, :boolean, :default => false unless column_exists?(:wk_trainings, :approval_required)
    add_column :wk_trainings, :cost_per_participant, :decimal, :precision => 12, :scale => 2 unless column_exists?(:wk_trainings, :cost_per_participant)
    add_column :wk_trainings, :currency, :string unless column_exists?(:wk_trainings, :currency)
    add_column :wk_trainings, :archived, :boolean, :default => false unless column_exists?(:wk_trainings, :archived)

    add_column :wk_training_sessions, :online_link, :string unless column_exists?(:wk_training_sessions, :online_link)
    add_column :wk_training_sessions, :trainer_user_id, :integer unless column_exists?(:wk_training_sessions, :trainer_user_id)
    add_column :wk_training_sessions, :trainer_external, :string unless column_exists?(:wk_training_sessions, :trainer_external)
    add_column :wk_training_sessions, :enrolment_deadline, :date unless column_exists?(:wk_training_sessions, :enrolment_deadline)
    add_column :wk_training_sessions, :notes, :text unless column_exists?(:wk_training_sessions, :notes)

    add_column :wk_training_session_attendees, :attendance, :string unless column_exists?(:wk_training_session_attendees, :attendance)
    add_column :wk_training_session_attendees, :result, :string unless column_exists?(:wk_training_session_attendees, :result)
    add_column :wk_training_session_attendees, :score, :decimal, :precision => 8, :scale => 2 unless column_exists?(:wk_training_session_attendees, :score)
    add_column :wk_training_session_attendees, :completed_on, :date unless column_exists?(:wk_training_session_attendees, :completed_on)
    add_column :wk_training_session_attendees, :certificate, :string unless column_exists?(:wk_training_session_attendees, :certificate)

    add_column :wk_training_assignments, :provider, :string unless column_exists?(:wk_training_assignments, :provider)
    add_column :wk_training_assignments, :certificate, :string unless column_exists?(:wk_training_assignments, :certificate)
    add_column :wk_training_assignments, :notes, :text unless column_exists?(:wk_training_assignments, :notes)
  end

  def down
    %i[code delivery provider valid_months approval_required cost_per_participant currency archived].each do |c|
      remove_column :wk_trainings, c if column_exists?(:wk_trainings, c)
    end
    %i[online_link trainer_user_id trainer_external enrolment_deadline notes].each do |c|
      remove_column :wk_training_sessions, c if column_exists?(:wk_training_sessions, c)
    end
    %i[attendance result score completed_on certificate].each do |c|
      remove_column :wk_training_session_attendees, c if column_exists?(:wk_training_session_attendees, c)
    end
    %i[provider certificate notes].each do |c|
      remove_column :wk_training_assignments, c if column_exists?(:wk_training_assignments, c)
    end
  end
end
