class AddExchangeRateHistoryAndManualFlag < ActiveRecord::Migration[7.0]
  def change
    unless column_exists?(:wk_ex_currency_rates, :is_manual)
      add_column :wk_ex_currency_rates, :is_manual, :boolean, default: false, null: false
    end

    unless table_exists?(:wk_exchange_rate_histories)
      create_table :wk_exchange_rate_histories do |t|
        t.string  :from_c,    limit: 10, null: false
        t.string  :to_c,      limit: 10, null: false
        t.decimal :ex_rate,   precision: 16, scale: 6, null: false
        t.date    :rate_date, null: false
        t.string  :provider,  limit: 50
        t.boolean :is_manual, default: false, null: false
        t.timestamps null: false
      end
      add_index :wk_exchange_rate_histories, [:from_c, :to_c, :rate_date], name: 'idx_wk_ex_rate_hist_pair_date'
    end
  end
end
