class AddPreferredNameToWkUsers < ActiveRecord::Migration[5.2]
  def change
    add_column :wk_users, :preferred_name, :string, :limit => 50 unless column_exists?(:wk_users, :preferred_name)
  end
end
