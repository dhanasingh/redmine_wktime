class WkCompensationStructure < ApplicationRecord
  STATUSES = %w[active inactive].freeze
  has_many :lines, -> { order(:sort_order) }, :class_name => 'WkCompensationStructureLine', :foreign_key => 'structure_id', :dependent => :destroy
  validates_presence_of :code, :name
  validates_inclusion_of :status, :in => STATUSES
end
