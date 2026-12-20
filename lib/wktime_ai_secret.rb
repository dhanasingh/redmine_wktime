# frozen_string_literal: true

# Keeps the AI endpoint's API key out of the plugin settings in clear text
# (Redmine stores plugin settings as plain strings). The key is encrypted with
# a key derived from Rails' secret_key_base and signed, so a tampered or
# foreign value is refused instead of being sent to an endpoint.
module WktimeAiSecret
  PURPOSE = 'wktime_ai_api_key'

  module_function

  def encrypt(value)
    return value if value.blank?

    encryptor.encrypt_and_sign(value.to_s)
  end

  # Returns the clear value, or the stored value as it is when it was written
  # before encryption (or by another installation's secret).
  def decrypt(value)
    return value if value.blank?

    encryptor.decrypt_and_verify(value.to_s)
  rescue ActiveSupport::MessageEncryptor::InvalidMessage, ArgumentError
    value.to_s
  end

  def encryptor
    @encryptor ||= begin
      key = ActiveSupport::KeyGenerator.new(Rails.application.secret_key_base)
                                      .generate_key(PURPOSE, 32)
      ActiveSupport::MessageEncryptor.new(key)
    end
  end
end
