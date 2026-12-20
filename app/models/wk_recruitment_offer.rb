class WkRecruitmentOffer < ApplicationRecord
  STATUSES = %w[draft sent accepted declined withdrawn].freeze

  belongs_to :application, :class_name => 'WkRecruitmentApplication', :foreign_key => :application_id
  belongs_to :position, :class_name => 'WkCrmEnumeration', :foreign_key => :position_id, :optional => true

  validates_presence_of :application_id
  validates_inclusion_of :status, :in => STATUSES
  scope :recent, -> { order(:id => :desc) }

  # The offer workflow: draft -> sent -> accepted | declined; draft or sent can
  # be withdrawn.
  EVENTS = {
    'send' => { 'from' => %w[draft], 'to' => 'sent' },
    'accept' => { 'from' => %w[sent], 'to' => 'accepted' },
    'decline' => { 'from' => %w[sent], 'to' => 'declined' },
    'withdraw' => { 'from' => %w[draft sent], 'to' => 'withdrawn' }
  }.freeze

  def self.events_for(status)
    EVENTS.select { |_event, rule| rule['from'].include?(status.to_s) }.keys
  end

  def apply_event(event)
    rule = EVENTS[event.to_s]
    return false if rule.nil? || !rule['from'].include?(status)
    self.status = rule['to']
    save
  end
end
