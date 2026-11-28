class WkInvoiceMailer < Mailer
  def send_invoice(to_email, invoice_number, body_text)
    mail(to: to_email, subject: "Invoice ##{invoice_number}") do |format|
      format.text { render plain: body_text }
    end
  end
end
