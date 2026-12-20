# Publication approval for a holiday. A holiday added by an HR user waits here
# until a holiday administrator approves or rejects it.
class WkHolidayApproval < ApplicationRecord
  STATUSES = %w[pending approved rejected].freeze

  belongs_to :holiday_calendar, :class_name => 'WkHolidayCalendar', :optional => true
  belongs_to :requested_by, :class_name => 'User', :foreign_key => 'requested_by_user_id', :optional => true
  belongs_to :decided_by, :class_name => 'User', :foreign_key => 'decided_by_user_id', :optional => true

  validates_presence_of :title
  validates_inclusion_of :status, :in => STATUSES

  scope :pending, -> { where(:status => 'pending').order(:created_at => :asc) }

  def decide(status, user, comment = nil, reason = nil)
    return false unless STATUSES.include?(status.to_s)
    update(:status => status.to_s, :decided_by_user_id => user&.id, :decided_at => Time.current,
           :comment => comment.presence || read_attribute(:comment), :reason => reason.presence || read_attribute(:reason))
  end
end
