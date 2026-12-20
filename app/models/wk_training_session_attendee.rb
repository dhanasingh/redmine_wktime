class WkTrainingSessionAttendee < ApplicationRecord
  STATUSES = %w[invited attended absent cancelled].freeze
  ATTENDANCE = %w[invited registered attended absent excused].freeze
  RESULTS = %w[pending passed failed incomplete].freeze

  belongs_to :session, :class_name => 'WkTrainingSession', :foreign_key => 'session_id'
  belongs_to :user
  belongs_to :created_by, :class_name => 'User', :foreign_key => 'created_by_user_id', :optional => true

  validates_presence_of :session_id, :user_id
  validates_inclusion_of :status, :in => STATUSES
  validates_uniqueness_of :user_id, :scope => :session_id

  scope :attended, -> { where(:status => 'attended') }
end
