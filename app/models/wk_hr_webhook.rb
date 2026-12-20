require 'openssl'

# An outbound HR webhook. Deliveries are JSON POSTs signed with HMAC-SHA256
# over "timestamp.body" in the X-HR-Signature header; payloads carry only the
# event, time, employee id and employee number.
class WkHrWebhook < ApplicationRecord
  EVENTS = {
    'employee.hired' => 'An employee was added',
    'employee.updated' => 'An employee profile changed',
    'employment.changed' => 'An employment change was recorded',
    'employee.termination_recorded' => 'A termination was recorded',
    'employee.rehired' => 'An employee was rehired'
  }.freeze

  has_many :deliveries, :class_name => 'WkHrWebhookDelivery', :foreign_key => 'webhook_id', :dependent => :destroy

  validates_presence_of :name, :url, :secret
  validates_length_of :name, :maximum => 100
  validates_length_of :url, :maximum => 500
  validates_length_of :secret, :maximum => 200
  validate :url_must_be_https

  def url_must_be_https
    return if url.blank?
    errors.add(:url, 'must start with https://') unless url.start_with?('https://')
  end

  def event_list
    events.to_s.split("\n").map(&:strip).reject(&:empty?)
  end

  def subscribes_to?(event)
    event_list.include?(event.to_s)
  end

  # Events are queued only while the HR webhook switch is on. The switch is the
  # "Webhooks" box on the plugin settings page; an installation that still has
  # the older wk_setting row keeps working until the box is saved.
  def self.enabled?
    settings = Setting.plugin_redmine_wktime || {}
    return settings['wktime_hr_webhooks'].to_s == '1' if settings.key?('wktime_hr_webhooks')
    WkSetting.where(:name => 'wktime_hr_webhooks_enabled').pluck(:value).first.to_s == '1'
  end

  def self.queue(event, employee)
    return unless enabled?
    where(:active => true).each do |webhook|
      next unless webhook.subscribes_to?(event)
      webhook.deliveries.create(:event => event,
                                :employee_number => employee&.employee_id,
                                :payload => { :event => event, :time => Time.current.iso8601,
                                              :employee_id => employee&.user_id,
                                              :employee_number => employee&.employee_id }.to_json,
                                :success => false)
    end
  end

  def self.sign(secret, timestamp, body)
    OpenSSL::HMAC.hexdigest('SHA256', secret.to_s, "#{timestamp}.#{body.to_s}")
  end
end
