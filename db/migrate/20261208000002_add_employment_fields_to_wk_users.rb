class AddEmploymentFieldsToWkUsers < ActiveRecord::Migration[6.1]
  def change
    unless column_exists?(:wk_users, :employment_type)
      add_column :wk_users, :employment_type, :string
    end
    unless column_exists?(:wk_users, :fte)
      add_column :wk_users, :fte, :decimal, :precision => 4, :scale => 2, :default => 1.0
    end
    unless column_exists?(:wk_users, :probation_end_date)
      add_column :wk_users, :probation_end_date, :date
    end
    unless column_exists?(:wk_users, :contract_end_date)
      add_column :wk_users, :contract_end_date, :date
    end
  end
end
