class PayslipTemplateSections < ActiveRecord::Migration[5.2]
  def up
    %i[sections section_order].each do |column|
      add_column :wk_payslip_templates, column, :text unless column_exists?(:wk_payslip_templates, column)
    end
  end

  def down
    %i[sections section_order].each do |column|
      remove_column :wk_payslip_templates, column if column_exists?(:wk_payslip_templates, column)
    end
  end
end
