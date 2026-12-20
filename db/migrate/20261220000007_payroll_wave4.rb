class PayrollWave4 < ActiveRecord::Migration[5.2]
  def up
    add_column :wk_payroll_groups, :first_period_on, :date unless column_exists?(:wk_payroll_groups, :first_period_on)
    add_column :wk_payroll_groups, :lock_reminder_days, :integer unless column_exists?(:wk_payroll_groups, :lock_reminder_days)
    add_column :wk_payroll_groups, :mode, :string unless column_exists?(:wk_payroll_groups, :mode)
    add_column :wk_payroll_groups, :currency, :string unless column_exists?(:wk_payroll_groups, :currency)
    add_column :wk_payroll_groups, :proration_basis, :string unless column_exists?(:wk_payroll_groups, :proration_basis)
    add_column :wk_payroll_groups, :unpaid_leave, :string unless column_exists?(:wk_payroll_groups, :unpaid_leave)
    add_column :wk_payroll_groups, :rule_pack_id, :integer unless column_exists?(:wk_payroll_groups, :rule_pack_id)
    add_column :wk_payroll_groups, :variance_threshold, :decimal, :precision => 6, :scale => 2 unless column_exists?(:wk_payroll_groups, :variance_threshold)
    add_column :wk_payroll_groups, :approval_levels, :integer unless column_exists?(:wk_payroll_groups, :approval_levels)
    add_column :wk_payroll_groups, :date_format, :string unless column_exists?(:wk_payroll_groups, :date_format)
    add_column :wk_payroll_groups, :decimal_mark, :string unless column_exists?(:wk_payroll_groups, :decimal_mark)
    add_column :wk_payroll_groups, :column_separator, :string unless column_exists?(:wk_payroll_groups, :column_separator)
    add_column :wk_payroll_groups, :notify_webhook, :string unless column_exists?(:wk_payroll_groups, :notify_webhook)

    unless table_exists?(:wk_payroll_code_mappings)
      create_table :wk_payroll_code_mappings do |t|
        t.integer :payroll_group_id, :null => false
        t.integer :position, :default => 0, :null => false
        t.string :event_code
        t.string :column_heading
        t.boolean :leave_out, :default => false, :null => false
        t.timestamps
      end
    end

    add_column :wk_payroll_identifiers, :payroll_group_id, :integer unless column_exists?(:wk_payroll_identifiers, :payroll_group_id)
    add_column :wk_payroll_identifiers, :effective_from, :date unless column_exists?(:wk_payroll_identifiers, :effective_from)
    add_column :wk_payroll_identifiers, :end_previous, :boolean, :default => false, :null => false unless column_exists?(:wk_payroll_identifiers, :end_previous)

    %w[region_code default_language payroll_frequency currency currency_symbol symbol_position decimal_mark
       thousands_separator digit_grouping decimal_places date_format visible_fields].each do |col|
      add_column :wk_payslip_countries, col.to_sym, :string unless column_exists?(:wk_payslip_countries, col)
    end
    add_column :wk_payslip_countries, :rtl_layout, :boolean, :default => false, :null => false unless column_exists?(:wk_payslip_countries, :rtl_layout)
    add_column :wk_payslip_countries, :space_between_symbol, :boolean, :default => true, :null => false unless column_exists?(:wk_payslip_countries, :space_between_symbol)

    %w[country_code entity_id published_version].each do |col|
      add_column :wk_payslip_templates, col.to_sym, :string unless column_exists?(:wk_payslip_templates, col)
    end
    %w[layout paper_size logo_position accent_colour footer_notes readme].each do |col|
      add_column :wk_payslip_templates, col.to_sym, :string unless column_exists?(:wk_payslip_templates, col)
    end
  end

  def down
    %w[first_period_on lock_reminder_days mode currency proration_basis unpaid_leave rule_pack_id
       variance_threshold approval_levels date_format decimal_mark column_separator notify_webhook].each do |col|
      remove_column :wk_payroll_groups, col.to_sym if column_exists?(:wk_payroll_groups, col)
    end
    drop_table :wk_payroll_code_mappings if table_exists?(:wk_payroll_code_mappings)
    %w[payroll_group_id effective_from end_previous].each do |col|
      remove_column :wk_payroll_identifiers, col.to_sym if column_exists?(:wk_payroll_identifiers, col)
    end
    %w[region_code default_language payroll_frequency currency currency_symbol symbol_position decimal_mark
       thousands_separator digit_grouping decimal_places date_format visible_fields rtl_layout space_between_symbol].each do |col|
      remove_column :wk_payslip_countries, col.to_sym if column_exists?(:wk_payslip_countries, col)
    end
    %w[country_code entity_id published_version layout paper_size logo_position accent_colour footer_notes readme].each do |col|
      remove_column :wk_payslip_templates, col.to_sym if column_exists?(:wk_payslip_templates, col)
    end
  end
end
