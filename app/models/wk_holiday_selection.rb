class WkHolidaySelection < ApplicationRecord
  STATES = %w[selected declined].freeze

  belongs_to :user
  belongs_to :holiday, :class_name => 'WkPublicHoliday'
  belongs_to :created_by, :class_name => 'User', :foreign_key => 'created_by_user_id', :optional => true

  validates_presence_of :user_id, :holiday_id, :year
  validates_inclusion_of :state, :in => STATES
  validates_uniqueness_of :holiday_id, :scope => [:user_id, :year]

  scope :selected, -> { where(:state => 'selected') }
end
