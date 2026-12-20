class CreateWkHrWebhooks < ActiveRecord::Migration[5.2]
  def change
    create_table :wk_hr_webhooks do |t|
      t.string :name, :null => false
      t.string :url, :null => false
      t.string :secret, :null => false
      t.boolean :active, :default => true, :null => false
      t.text :events
      t.integer :created_by_user_id
      t.timestamps
    end
    add_index :wk_hr_webhooks, :name, :name => 'index_wk_hr_webhooks_on_name'

    create_table :wk_hr_webhook_deliveries do |t|
      t.integer :webhook_id, :null => false
      t.string :event
      t.string :employee_number
      t.text :payload
      t.integer :response_code
      t.boolean :success, :default => false, :null => false
      t.datetime :delivered_at
      t.timestamps
    end
    add_index :wk_hr_webhook_deliveries, :webhook_id, :name => 'index_wk_hr_webhook_deliveries_on_webhook'
  end
end
