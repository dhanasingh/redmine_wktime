class WkHrDocumentCategory < ApplicationRecord
  CONFIDENTIALITY = %w[normal confidential restricted].freeze
  validates_presence_of :name
  validates_inclusion_of :confidentiality, :in => CONFIDENTIALITY
  has_many :documents, :class_name => 'WkHrDocument', :foreign_key => 'category_id', :dependent => :nullify
end
