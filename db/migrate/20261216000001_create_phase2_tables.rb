class CreatePhase2Tables < ActiveRecord::Migration[7.0]
  def up
    unless table_exists?(:wk_training_session_attendees)
      create_table :wk_training_session_attendees do |t|
        t.integer :session_id, :null => false
        t.integer :user_id, :null => false
        t.string :status, :default => 'invited'
        t.date :attended_on
        t.string :note
        t.integer :created_by_user_id
        t.timestamps
      end
      add_index :wk_training_session_attendees, [:session_id, :user_id], :name => 'idx_wk_training_attendees_unique', :unique => true
    end

    unless table_exists?(:wk_hr_document_versions)
      create_table :wk_hr_document_versions do |t|
        t.integer :document_id, :null => false
        t.integer :version, :null => false, :default => 1
        t.string :file_name
        t.integer :attachment_id
        t.string :note
        t.integer :uploaded_by_user_id
        t.date :uploaded_on
        t.timestamps
      end
      add_index :wk_hr_document_versions, [:document_id, :version], :name => 'idx_wk_hr_doc_versions_unique', :unique => true
    end
    add_column :wk_hr_documents, :attachment_id, :integer unless column_exists?(:wk_hr_documents, :attachment_id)

    unless table_exists?(:wk_employee_assets)
      create_table :wk_employee_assets do |t|
        t.integer :user_id, :null => false
        t.string :name, :null => false
        t.string :kind
        t.string :serial_number
        t.date :issued_on
        t.date :returned_on
        t.decimal :value, :precision => 14, :scale => 2
        t.string :currency
        t.text :notes
        t.integer :attachment_id
        t.integer :created_by_user_id
        t.timestamps
      end
      add_index :wk_employee_assets, :user_id, :name => 'idx_wk_employee_assets_user'
    end

    unless table_exists?(:wk_expense_claim_lines)
      create_table :wk_expense_claim_lines do |t|
        t.integer :report_id, :null => false
        t.integer :category_id
        t.string :description
        t.date :spent_on
        t.decimal :amount, :precision => 14, :scale => 2, :default => 0
        t.string :currency
        t.string :receipt_no
        t.timestamps
      end
      add_index :wk_expense_claim_lines, :report_id, :name => 'idx_wk_expense_claim_lines_report'
    end
    add_column :wk_expense_reports, :advance_id, :integer unless column_exists?(:wk_expense_reports, :advance_id)

    add_column :wk_recruitment_candidates, :cv_attachment_id, :integer unless column_exists?(:wk_recruitment_candidates, :cv_attachment_id)
    add_column :wk_recruitment_requisitions, :approval_rule, :string, :default => 'any' unless column_exists?(:wk_recruitment_requisitions, :approval_rule)
  end

  def down
    remove_column :wk_recruitment_requisitions, :approval_rule if column_exists?(:wk_recruitment_requisitions, :approval_rule)
    remove_column :wk_recruitment_candidates, :cv_attachment_id if column_exists?(:wk_recruitment_candidates, :cv_attachment_id)
    remove_column :wk_expense_reports, :advance_id if column_exists?(:wk_expense_reports, :advance_id)
    remove_column :wk_hr_documents, :attachment_id if column_exists?(:wk_hr_documents, :attachment_id)
    %w[wk_expense_claim_lines wk_employee_assets wk_hr_document_versions wk_training_session_attendees].each do |t|
      drop_table t if table_exists?(t)
    end
  end
end
