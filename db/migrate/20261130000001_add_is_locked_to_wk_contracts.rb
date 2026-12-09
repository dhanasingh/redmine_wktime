class AddIsLockedToWkContracts < ActiveRecord::Migration[6.1]
  def change
    return unless table_exists?(:wk_contracts)

    add_column :wk_contracts, :is_locked, :boolean, default: false, null: false unless column_exists?(:wk_contracts, :is_locked)
  end
end
