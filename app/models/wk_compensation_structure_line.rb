class WkCompensationStructureLine < ApplicationRecord
  USES = %w[yes no optional].freeze
  belongs_to :structure, :class_name => 'WkCompensationStructure', :foreign_key => 'structure_id'
  belongs_to :component, :class_name => 'WkCompensationComponent', :foreign_key => 'component_id'
  validates_presence_of :structure_id, :component_id
  validates_inclusion_of :use, :in => USES
end
