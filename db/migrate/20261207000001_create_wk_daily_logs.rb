# frozen_string_literal: true

class CreateWkDailyLogs < ActiveRecord::Migration[6.1]
  def change
    create_table :wk_daily_logs do |t|
      t.integer :user_id, null: false
      t.date :log_date, null: false
      t.text :user_notes
      t.text :compiled_summary
      t.boolean :ai_generated, default: false, null: false
      t.boolean :skipped, default: false, null: false
      t.timestamps
    end

    add_index :wk_daily_logs, [:user_id, :log_date], unique: true
  end
end
