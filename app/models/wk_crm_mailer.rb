class WkCrmMailer < Mailer
  def contact_email(to_email, subject_text, body_text)
    @body_text = body_text
    mail(to: to_email, subject: subject_text) do |format|
      format.text { render plain: body_text }
    end
  end
end
