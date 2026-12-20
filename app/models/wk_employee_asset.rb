class WkEmployeeAsset < ApplicationRecord
  KINDS = %w[laptop phone tablet vehicle keys card other].freeze

  belongs_to :user
  belongs_to :created_by, :class_name => 'User', :foreign_key => 'created_by_user_id', :optional => true

  validates_presence_of :user_id, :name
  validates_inclusion_of :kind, :in => KINDS, :allow_blank => true

  scope :recent, -> { order(:returned_on => :asc, :id => :desc) }

  def returned?
    returned_on.present?
  end

  def status_label
    return 'Returned ' + returned_on.to_s if returned?
    'Issued'
  end
end
