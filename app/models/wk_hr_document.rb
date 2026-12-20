class WkHrDocument < ApplicationRecord
  CONFIDENTIALITY = %w[normal confidential restricted].freeze
  belongs_to :user
  belongs_to :category, :class_name => 'WkHrDocumentCategory', :foreign_key => 'category_id', :optional => true
  has_many :versions, -> { order(:version => :desc) }, :class_name => 'WkHrDocumentVersion', :foreign_key => 'document_id', :dependent => :destroy
  validates_presence_of :user_id, :title
  validates_inclusion_of :confidentiality, :in => CONFIDENTIALITY
  scope :recent, -> { order(:expires_on => :asc, :id => :desc) }

  # Machine key of the document state, so the view can localise it.
  def status_key
    return 'expired' if expires_on.present? && expires_on < Date.current
    return 'expiring_soon' if expires_on.present? && expires_on <= Date.current + 30
    'current'
  end

  def status_label
    return 'Expired' if expires_on.present? && expires_on < Date.current
    return 'Expiring soon' if expires_on.present? && expires_on <= Date.current + 30
    'Valid'
  end

  def visible_to?(viewer)
    return true if viewer.admin? || viewer.id == user_id
    visible_to_employee
  end
end
