class WkProductAttrGroup < ApplicationRecord
  belongs_to :product, class_name: 'WkProduct'
  belongs_to :attribute_group, class_name: 'WkAttributeGroup'

  validates :attribute_group_id, uniqueness: { scope: :product_id }
end
