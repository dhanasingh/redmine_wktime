class AddRecurringAndPublicTokenToWkInvoices < ActiveRecord::Migration[6.1]
  def change
    return unless table_exists?(:wk_invoices)

    add_column :wk_invoices, :is_recurring, :boolean, default: false, null: false unless column_exists?(:wk_invoices, :is_recurring)
    add_column :wk_invoices, :recurrence_interval, :string unless column_exists?(:wk_invoices, :recurrence_interval)
    add_column :wk_invoices, :public_token, :string unless column_exists?(:wk_invoices, :public_token)
  end
end
