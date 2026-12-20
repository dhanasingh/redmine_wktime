class WkEmployeeQualification < ApplicationRecord
  KINDS = %w[degree certification licence training other].freeze

  belongs_to :user
  belongs_to :verified_by, :class_name => 'User', :foreign_key => 'verified_by_user_id', :optional => true
  belongs_to :created_by, :class_name => 'User', :foreign_key => 'created_by_user_id', :optional => true

  validates_presence_of :user_id, :name
  validates_inclusion_of :kind, :in => KINDS, :allow_blank => true

  scope :recent, -> { order(:expires_on => :asc, :id => :desc) }
  scope :expiring_before, ->(date) { where.not(:expires_on => nil).where('expires_on <= ?', date) }

  def expired?(on_date = Date.current)
    expires_on.present? && expires_on <= on_date
  end

  def status_label(on_date = Date.current)
    return 'Expired' if expired?(on_date)
    return 'Expires ' + expires_on.to_s if expires_on.present?
    'Current'
  end
end
