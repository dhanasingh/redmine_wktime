class WkHrDocumentVersion < ApplicationRecord
  belongs_to :document, :class_name => 'WkHrDocument', :foreign_key => 'document_id'
  belongs_to :uploaded_by, :class_name => 'User', :foreign_key => 'uploaded_by_user_id', :optional => true

  validates_presence_of :document_id, :version

  scope :recent, -> { order(:version => :desc) }

  def self.next_version(document_id)
    where(:document_id => document_id).maximum(:version).to_i + 1
  end
end
