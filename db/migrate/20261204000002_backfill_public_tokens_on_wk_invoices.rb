require 'securerandom'

class BackfillPublicTokensOnWkInvoices < ActiveRecord::Migration[6.1]
  class InvoiceRecord < ActiveRecord::Base
    self.table_name = 'wk_invoices'
  end

  def up
    return unless table_exists?(:wk_invoices) && column_exists?(:wk_invoices, :public_token)

    InvoiceRecord.reset_column_information
    InvoiceRecord.where(invoice_type: 'I', public_token: nil).find_each do |invoice|
      invoice.update_column(:public_token, SecureRandom.urlsafe_base64(24))
    end

    add_index :wk_invoices, :public_token, unique: true unless index_exists?(:wk_invoices, :public_token)
  end

  def down
    remove_index :wk_invoices, :public_token if index_exists?(:wk_invoices, :public_token)
  end
end
