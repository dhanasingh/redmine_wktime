class AddCrmFieldsToWkIssues < ActiveRecord::Migration[6.1]
  def change
    return unless table_exists?(:wk_issues)

    add_column :wk_issues, :contact_id, :integer unless column_exists?(:wk_issues, :contact_id)
    add_column :wk_issues, :account_id, :integer unless column_exists?(:wk_issues, :account_id)
  end
end
