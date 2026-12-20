class DropDeadSettings < ActiveRecord::Migration[7.0]
  # Settings that no code path could enforce, removed as part of the
  # stored-but-not-enforced sweep. Each one is listed with the reason it
  # cannot be honoured in this schema.
  DEAD = {
    'wk_leave_ledger_entries'   => %w[leave_request_id],
    'wk_recruitment_candidates' => %w[cv_file_name],
    'wk_recruitment_requisitions' => %w[internal_posting posting_visibility],
    'wk_expense_policies'       => %w[allowed_currencies mileage_rate mileage_unit],
    'wk_expense_categories'     => %w[receipt_required_above],
    'wk_attendance_policies'    => %w[require_approval]
  }.freeze

  def up
    DEAD.each do |table, columns|
      next unless table_exists?(table)
      columns.each do |column|
        remove_column table, column if column_exists?(table, column)
      end
    end
  end

  def down
    add_column :wk_leave_ledger_entries, :leave_request_id, :integer unless column_exists?(:wk_leave_ledger_entries, :leave_request_id)
    add_column :wk_recruitment_candidates, :cv_file_name, :string unless column_exists?(:wk_recruitment_candidates, :cv_file_name)
    add_column :wk_recruitment_requisitions, :internal_posting, :boolean, :default => false unless column_exists?(:wk_recruitment_requisitions, :internal_posting)
    add_column :wk_recruitment_requisitions, :posting_visibility, :string unless column_exists?(:wk_recruitment_requisitions, :posting_visibility)
    add_column :wk_expense_policies, :allowed_currencies, :string unless column_exists?(:wk_expense_policies, :allowed_currencies)
    add_column :wk_expense_policies, :mileage_rate, :decimal unless column_exists?(:wk_expense_policies, :mileage_rate)
    add_column :wk_expense_policies, :mileage_unit, :string unless column_exists?(:wk_expense_policies, :mileage_unit)
    add_column :wk_expense_categories, :receipt_required_above, :decimal unless column_exists?(:wk_expense_categories, :receipt_required_above)
    add_column :wk_attendance_policies, :require_approval, :boolean, :default => false unless column_exists?(:wk_attendance_policies, :require_approval)
  end
end
