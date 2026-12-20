class CreateWkCrmContactIssues < ActiveRecord::Migration[5.2]
  def change
    create_table :wk_crm_contact_issues do |t|
      t.integer :contact_id, :null => false
      t.integer :issue_id, :null => false
      t.timestamps
    end
    add_index :wk_crm_contact_issues, [:contact_id, :issue_id], :unique => true,
              :name => 'index_wk_crm_contact_issues_unique'
    add_index :wk_crm_contact_issues, :issue_id
  end
end
