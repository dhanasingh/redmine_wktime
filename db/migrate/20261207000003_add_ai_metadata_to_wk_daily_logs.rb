# frozen_string_literal: true

class AddAiMetadataToWkDailyLogs < ActiveRecord::Migration[6.1]
  def change
    return unless table_exists?(:wk_daily_logs)

    add_column :wk_daily_logs, :ai_provider, :string unless column_exists?(:wk_daily_logs, :ai_provider)
    add_column :wk_daily_logs, :ai_model, :string unless column_exists?(:wk_daily_logs, :ai_model)
  end
end
