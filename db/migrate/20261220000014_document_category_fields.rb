class DocumentCategoryFields < ActiveRecord::Migration[5.2]
  def up
    add_column :wk_hr_document_categories, :default_validity_months, :integer unless column_exists?(:wk_hr_document_categories, :default_validity_months)
    add_column :wk_hr_document_categories, :sort_order, :integer unless column_exists?(:wk_hr_document_categories, :sort_order)
    add_column :wk_hr_document_categories, :retention_note, :text unless column_exists?(:wk_hr_document_categories, :retention_note)
  end

  def down
    %i[default_validity_months sort_order retention_note].each do |c|
      remove_column :wk_hr_document_categories, c if column_exists?(:wk_hr_document_categories, c)
    end
  end
end
