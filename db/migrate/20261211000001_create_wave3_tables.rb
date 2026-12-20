class CreateWave3Tables < ActiveRecord::Migration[6.1]
  def change
    unless table_exists?(:wk_announcements)
      create_table :wk_announcements do |t|
        t.string   :title, null: false
        t.text     :body
        t.string   :audience_kind, default: 'all', null: false
        t.string   :status, default: 'draft', null: false
        t.string   :publish_mode, default: 'now', null: false
        t.datetime :publish_at
        t.datetime :expires_at
        t.boolean  :requires_acknowledgement, default: false, null: false
        t.boolean  :send_email, default: false, null: false
        t.integer  :created_by_user_id
        t.timestamps null: false
      end
      add_index :wk_announcements, :status
    end

    unless table_exists?(:wk_announcement_audiences)
      create_table :wk_announcement_audiences do |t|
        t.integer :announcement_id, null: false
        t.string  :audience_type, null: false
        t.integer :audience_id, null: false
      end
      add_index :wk_announcement_audiences, [:announcement_id, :audience_type, :audience_id],
                unique: true, name: 'idx_wk_ann_audience_unique'
    end

    unless table_exists?(:wk_announcement_acknowledgements)
      create_table :wk_announcement_acknowledgements do |t|
        t.integer  :announcement_id, null: false
        t.integer  :user_id, null: false
        t.datetime :acknowledged_at, null: false
      end
      add_index :wk_announcement_acknowledgements, [:announcement_id, :user_id],
                unique: true, name: 'idx_wk_ann_ack_unique'
    end

    unless table_exists?(:wk_hr_document_categories)
      create_table :wk_hr_document_categories do |t|
        t.string  :name, null: false
        t.string  :code
        t.string  :confidentiality, default: 'normal', null: false
        t.boolean :visible_to_employee, default: true, null: false
        t.boolean :active, default: true, null: false
        t.timestamps null: false
      end
    end

    unless table_exists?(:wk_hr_documents)
      create_table :wk_hr_documents do |t|
        t.integer :user_id, null: false
        t.integer :category_id
        t.string  :title, null: false
        t.date    :issued_on
        t.date    :expires_on
        t.string  :confidentiality, default: 'normal', null: false
        t.boolean :visible_to_employee, default: true, null: false
        t.boolean :requires_acknowledgement, default: false, null: false
        t.text    :description
        t.string  :file_name
        t.integer :created_by_user_id
        t.timestamps null: false
      end
      add_index :wk_hr_documents, [:user_id, :category_id]
    end

    unless table_exists?(:wk_expense_categories)
      create_table :wk_expense_categories do |t|
        t.string  :code
        t.string  :name, null: false
        t.string  :kind, default: 'expense', null: false
        t.string  :gl_code
        t.decimal :receipt_required_above, :precision => 12, :scale => 2
        t.integer :sort_order, :default => 0
        t.string  :status, default: 'active', null: false
        t.text    :description
        t.timestamps null: false
      end
    end

    unless table_exists?(:wk_expense_advances)
      create_table :wk_expense_advances do |t|
        t.integer :user_id, null: false
        t.string  :purpose
        t.decimal :amount, :precision => 12, :scale => 2, :default => 0
        t.date    :needed_on
        t.date    :settle_by
        t.string  :status, default: 'requested', null: false
        t.timestamps null: false
      end
      add_index :wk_expense_advances, :user_id
    end

    unless table_exists?(:wk_expense_reports)
      create_table :wk_expense_reports do |t|
        t.integer :user_id, null: false
        t.string  :reference
        t.string  :title, null: false
        t.text    :purpose
        t.decimal :total, :precision => 12, :scale => 2, :default => 0
        t.decimal :outstanding, :precision => 12, :scale => 2, :default => 0
        t.string  :status, default: 'draft', null: false
        t.timestamps null: false
      end
      add_index :wk_expense_reports, :user_id
    end

    unless table_exists?(:wk_expense_policies)
      create_table :wk_expense_policies do |t|
        t.string   :name, null: false
        t.string   :scope_kind, default: 'global', null: false
        t.integer  :scope_id
        t.integer  :priority, default: 0
        t.string   :allowed_currencies
        t.decimal  :mileage_rate, :precision => 8, :scale => 2
        t.string   :mileage_unit
        t.date     :effective_from
        t.date     :effective_to
        t.boolean  :block_duplicates, default: false, null: false
        t.string   :status, default: 'active', null: false
        t.text     :description
        t.timestamps null: false
      end
    end

    unless table_exists?(:wk_payroll_assignments)
      create_table :wk_payroll_assignments do |t|
        t.integer :user_id, null: false
        t.integer :payroll_group_id
        t.string  :payroll_ref
        t.date    :effective_from, null: false
        t.date    :effective_to
        t.timestamps null: false
      end
      add_index :wk_payroll_assignments, [:user_id, :effective_from]
    end
  end
end
