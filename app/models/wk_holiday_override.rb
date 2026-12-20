class WkHolidayOverride < ApplicationRecord
  STATES = %w[holiday workday].freeze

  belongs_to :user
  belongs_to :created_by, :class_name => 'User', :foreign_key => 'created_by_user_id', :optional => true

  validates_presence_of :user_id, :override_date
  validates_inclusion_of :state, :in => STATES

  scope :between, ->(from, to) { where(:override_date => from..to) }
end
