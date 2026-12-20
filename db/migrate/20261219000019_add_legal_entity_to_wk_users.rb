class AddLegalEntityToWkUsers < ActiveRecord::Migration[5.2]
  def change
    add_column :wk_users, :legal_entity_id, :integer
  end
end
