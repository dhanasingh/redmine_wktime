class CreateWkAttributeLinks < ActiveRecord::Migration[4.2]
  def up
    create_table :wk_product_attr_groups do |t|
      t.references :product, null: false, index: true
      t.references :attribute_group, null: false, index: true
      t.timestamps null: false
    end
    add_index :wk_product_attr_groups, [:product_id, :attribute_group_id], unique: true,
              name: 'idx_wk_product_attr_groups_unique'

    create_table :wk_inv_item_attributes do |t|
      t.references :inventory_item, null: false, index: true
      t.references :product_attribute, null: false, index: true
      t.timestamps null: false
    end
    add_index :wk_inv_item_attributes, [:inventory_item_id, :product_attribute_id], unique: true,
              name: 'idx_wk_inv_item_attributes_unique'

    execute <<~SQL
      INSERT INTO wk_product_attr_groups
        (product_id, attribute_group_id, created_at, updated_at)
      SELECT id, attribute_group_id, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP
      FROM wk_products WHERE attribute_group_id IS NOT NULL
    SQL

    execute <<~SQL
      INSERT INTO wk_inv_item_attributes
        (inventory_item_id, product_attribute_id, created_at, updated_at)
      SELECT id, product_attribute_id, CURRENT_TIMESTAMP, CURRENT_TIMESTAMP
      FROM wk_inventory_items WHERE product_attribute_id IS NOT NULL
    SQL

    remove_reference :wk_products, :attribute_group, index: true
    remove_reference :wk_inventory_items, :product_attribute, index: true
  end

  def down
    add_reference :wk_inventory_items, :product_attribute, type: :integer, null: true, index: true
    execute <<~SQL
      UPDATE wk_inventory_items
      SET product_attribute_id = (
        SELECT product_attribute_id FROM wk_inv_item_attributes
        WHERE inventory_item_id = wk_inventory_items.id ORDER BY id LIMIT 1
      )
    SQL

    add_reference :wk_products, :attribute_group, type: :integer, null: true, index: true
    execute <<~SQL
      UPDATE wk_products
      SET attribute_group_id = (
        SELECT attribute_group_id FROM wk_product_attr_groups
        WHERE product_id = wk_products.id ORDER BY id LIMIT 1
      )
    SQL
    change_column_null :wk_products, :attribute_group_id, false
    drop_table :wk_inv_item_attributes
    drop_table :wk_product_attr_groups
  end
end
