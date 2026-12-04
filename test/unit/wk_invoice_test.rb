require File.expand_path('../../test_helper', __FILE__)

class WkInvoiceTest < ActiveSupport::TestCase

  def test_truth
    assert true
  end

  def test_generates_public_token_for_customer_invoice
    invoice = WkInvoice.new(invoice_type: 'I')
    invoice.generate_public_token
    assert invoice.public_token.present?
  end

  def test_does_not_generate_public_token_for_supplier_invoice
    invoice = WkInvoice.new(invoice_type: 'SI')
    invoice.generate_public_token
    assert_nil invoice.public_token
  end

  def test_keeps_existing_public_token
    invoice = WkInvoice.new(invoice_type: 'I', public_token: 'existing')
    invoice.generate_public_token
    assert_equal 'existing', invoice.public_token
  end
end
