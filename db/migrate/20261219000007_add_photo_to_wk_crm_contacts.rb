class AddPhotoToWkCrmContacts < ActiveRecord::Migration[5.2]
  def change
    add_column :wk_crm_contacts, :photo_file_name, :string
    add_column :wk_crm_contacts, :photo_content_type, :string
    add_column :wk_crm_contacts, :photo_data, :binary
  end
end
