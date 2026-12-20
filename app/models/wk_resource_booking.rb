class WkResourceBooking < ApplicationRecord
  ITEM_TYPES = %w[meeting support issue training other].freeze

  belongs_to :user
  belongs_to :project, :optional => true
  belongs_to :issue, :optional => true
  belongs_to :created_by, :class_name => 'User', :foreign_key => 'created_by_user_id', :optional => true

  validates_presence_of :user_id, :title, :start_at, :end_at
  validates_inclusion_of :item_type, :in => ITEM_TYPES
  validate :end_after_start

  scope :between, ->(from, to) { where('start_at <= ? AND end_at >= ?', to.to_date.end_of_day, from.to_date.beginning_of_day) }
  scope :recent, -> { order(:start_at => :desc, :id => :desc) }

  def end_after_start
    return if start_at.blank? || end_at.blank?
    errors.add(:end_at, I18n.t(:error_wk_booking_end_before_start)) if end_at <= start_at
  end

  def hours
    return 0.0 if start_at.blank? || end_at.blank?
    ((end_at - start_at) / 3600.0).round(2)
  end
end
