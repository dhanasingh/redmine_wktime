class WkInvItemAttribute < ApplicationRecord
  belongs_to :inventory_item, class_name: 'WkInventoryItem'
  belongs_to :product_attribute, class_name: 'WkProductAttribute'

  validates :product_attribute_id, uniqueness: { scope: :inventory_item_id }
  validate :attribute_belongs_to_product

  private

  def attribute_belongs_to_product
    return unless inventory_item && product_attribute

    unless inventory_item.product_item&.product&.attribute_group_ids&.include?(product_attribute.group_id)
      errors.add(:product_attribute_id, :invalid)
    end
  end
end
