class PayslipCountryRequirements < ActiveRecord::Migration[5.2]
  def up
    %i[required_employee_fields required_employer_fields statutory_fields].each do |column|
      add_column :wk_payslip_countries, column, :text unless column_exists?(:wk_payslip_countries, column)
    end
  end

  def down
    %i[required_employee_fields required_employer_fields statutory_fields].each do |column|
      remove_column :wk_payslip_countries, column if column_exists?(:wk_payslip_countries, column)
    end
  end
end
