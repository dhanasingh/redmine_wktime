# frozen_string_literal: true

class CreateWkDailyLogAnswers < ActiveRecord::Migration[6.1]
  def change
    unless table_exists?(:wk_daily_log_answers)
      create_table :wk_daily_log_answers do |t|
        t.integer :daily_log_id, null: false
        t.integer :position, default: 0, null: false
        # Snapshot of the question text at the time it was asked. Kept so that
        # editing the questionnaire later never rewrites historical answers.
        t.text :question
        t.text :answer
        t.boolean :is_required, default: true, null: false
        t.timestamps
      end

      add_index :wk_daily_log_answers, [:daily_log_id, :position], name: 'idx_wk_daily_log_answers_log_pos'
    end

    # Keep the objective, uncompressed record next to the AI-formatted summary
    # so a log can always be audited against what actually happened.
    if table_exists?(:wk_daily_logs) && !column_exists?(:wk_daily_logs, :compiled_raw)
      add_column :wk_daily_logs, :compiled_raw, :text
    end
  end
end
