class WkHrWebhookDelivery < ApplicationRecord
  belongs_to :webhook, :class_name => 'WkHrWebhook'
end
