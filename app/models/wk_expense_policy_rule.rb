class WkExpensePolicyRule < ApplicationRecord
  ENFORCEMENTS = %w[warn block].freeze
  belongs_to :policy, :class_name => 'WkExpensePolicy', :foreign_key => 'policy_id'
  belongs_to :category, :class_name => 'WkExpenseCategory', :foreign_key => 'category_id', :optional => true
  validates_inclusion_of :enforcement, :in => ENFORCEMENTS

  scope :for_category, ->(category_id) { where(:category_id => category_id) }
end
