class CreateWkPayslipEntities < ActiveRecord::Migration[5.2]
  def change
    create_table :wk_payslip_entities do |t|
      t.string :name, :null => false
      t.string :legal_name
      t.string :code, :null => false
      t.string :country_code, :limit => 2
      t.string :region_code, :limit => 10
      t.string :default_currency, :limit => 3
      t.text :address
      t.text :registration
      t.string :contact_email
      t.string :contact_phone, :limit => 40
      t.string :reference_pattern, :null => false
      t.integer :fiscal_year_start_month, :default => 1, :null => false
      t.string :status, :default => 'active', :null => false
      t.binary :logo_data
      t.string :logo_filename
      t.string :logo_content_type
      t.integer :created_by_user_id
      t.timestamps
    end
    add_index :wk_payslip_entities, :code, :unique => true, :name => 'index_wk_payslip_entities_on_code'
  end
end
