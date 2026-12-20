class WkPayrollRuleLine < ApplicationRecord
  belongs_to :rule_pack, :class_name => 'WkPayrollRulePack', :foreign_key => 'rule_pack_id'
  belongs_to :component, :class_name => 'WkCompensationComponent', :foreign_key => 'component_id'

  validates_presence_of :rule_pack_id, :component_id
  validates_inclusion_of :use, :in => WkPayrollRulePack::USES
  validates_uniqueness_of :component_id, :scope => :rule_pack_id
end
