class WkAttendanceCorrection < ApplicationRecord
  STATES = %w[pending approved rejected withdrawn reopened].freeze
  belongs_to :user
  belongs_to :decided_by, :class_name => 'User', :foreign_key => 'decided_by_user_id', :optional => true
  validates_presence_of :user_id, :work_on
  validates_inclusion_of :state, :in => STATES
  scope :pending, -> { where(:state => 'pending') }
  scope :recent, -> { order(:work_on => :desc, :id => :desc) }
end
