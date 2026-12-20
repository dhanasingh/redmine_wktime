require_relative '../wktime_test_helper'

class WkPayrollEngineTest < WktimeTestCase
  setup do
    @employee = create_test_user('pay_emp', false, 'E7001')
    @employee.wk_user.update_column(:fte, 1.0)
    @group = WkPayrollGroup.create!(:name => 'DE staff', :active => true, :country_code => 'DE')
    WkPayslipCountry.create!(:country => 'Germany', :code => 'DE', :active => true, :tax_rate => 20, :tax_allowance => 1000)
    @hra = WkCompensationComponent.create!(:code => 'HRA', :name => 'HRA', :kind => 'earning', :calculation => 'percent',
                                           :percent => 20, :percent_of => 'base', :rounding => 'nearest',
                                           :rounding_precision => 2, :status => 'active')
    @insurance = WkCompensationComponent.create!(:code => 'INS', :name => 'Insurance', :kind => 'deduction',
                                                 :calculation => 'percent', :percent => 5, :percent_of => 'gross',
                                                 :rounding => 'nearest', :rounding_precision => 2, :status => 'active')
    @pack = WkPayrollRulePack.create!(:name => 'DE pack', :payroll_group_id => @group.id, :country_code => 'DE',
                                      :currency => 'EUR', :active => true, :priority => 1,
                                      :effective_from => Date.new(2026, 1, 1))
    WkPayrollRuleLine.create!(:rule_pack_id => @pack.id, :component_id => @hra.id, :use => 'yes', :sort_order => 1)
    WkPayrollRuleLine.create!(:rule_pack_id => @pack.id, :component_id => @insurance.id, :use => 'yes', :sort_order => 2)
    WkPayrollAssignment.create!(:user_id => @employee.id, :payroll_group_id => @group.id, :effective_from => Date.new(2026, 1, 1))
    WkCompensationRevision.create!(:employee_id => @employee.id, :effective_from => Date.new(2026, 1, 1),
                                  :pay_basis => 'monthly', :base_amount => 5000, :currency => 'EUR', :status => 'approved')
    @period = WkPayrollPeriod.create!(:name => 'Dec 2026', :starts_on => Date.new(2026, 12, 1),
                                      :ends_on => Date.new(2026, 12, 31), :status => 'open')
    @run = WkPayrollRun.create!(:period_id => @period.id, :status => 'draft')
  end

  test 'rule pack is picked for the payroll group' do
    assert_equal @pack, WkPayrollRulePack.for_group_on(@group.id, Date.new(2026, 12, 31))
    assert_nil WkPayrollRulePack.for_group_on(@group.id, Date.new(2025, 12, 31))
  end

  test 'run calculates base, percent earning, deduction and country tax' do
    count = WkPayrollCalculator.calculate_run(@run)
    assert_equal 1, count
    payslip = WkPayslip.find_by(:user_id => @employee.id, :period_name => 'Dec 2026')
    assert_equal 6000.0, payslip.gross.to_f      # 5000 base + 20 % HRA
    assert_equal 1300.0, payslip.deductions.to_f # 300 insurance (5 % of 6000) + 1000 tax ((6000-1000)*20 %)
    assert_equal 4700.0, payslip.net.to_f
    assert_equal 'EUR', payslip.currency
    assert payslip.calculated?
    assert_equal %w[BASE HRA INS TAX], payslip.lines.ordered.map(&:code)
    @run.reload
    assert_equal 1, @run.employee_count
    assert_equal 6000.0, @run.total_gross.to_f
  end

  test 'employees without a payroll assignment are skipped' do
    other = create_test_user('no_assign')
    WkPayrollCalculator.calculate_run(@run)
    assert_nil WkPayslip.find_by(:user_id => other.id)
  end

  test 'unpaid leave, unpaid days are deducted at base over working days' do
    issue = create_leave_type_issue('Unpaid leave', false)
    create_approved_leave(@employee, issue, Date.new(2026, 12, 7), Date.new(2026, 12, 8))
    WkPayrollCalculator.calculate_run(@run)
    payslip = WkPayslip.find_by(:user_id => @employee.id, :period_name => 'Dec 2026')
    unpaid = payslip.lines.detect { |l| l.source == 'unpaid_leave' }
    assert_not_nil unpaid
    working_days = (Date.new(2026, 12, 1)..Date.new(2026, 12, 31)).count { |d| WkLeaveRule.working_date?(@employee.id, d) }
    assert_in_delta 2 * (5000.0 / working_days), unpaid.amount.to_f, 0.01
  end

  test 'a rule line marked no is not paid' do
    @pack.lines.where(:component_id => @hra.id).update_all(:use => 'no')
    WkPayrollCalculator.calculate_run(@run)
    payslip = WkPayslip.find_by(:user_id => @employee.id, :period_name => 'Dec 2026')
    assert_equal 5000.0, payslip.gross.to_f
    refute_includes payslip.lines.map(&:code), 'HRA'
  end

  test 'payslip PDF renders the payslip' do
    WkPayrollCalculator.calculate_run(@run)
    payslip = WkPayslip.find_by(:user_id => @employee.id, :period_name => 'Dec 2026')
    controller = WkpayrolladminController.new
    pdf = controller.send(:build_payslip_pdf, payslip)
    assert_equal '%PDF-', pdf[0, 5]
  end

  test 'country tax follows the progressive brackets when they are configured' do
    country = WkPayslipCountry.find_by(:code => 'DE')
    country.tax_brackets.create!(:from_amount => 0, :to_amount => 3000, :rate => 10)
    country.tax_brackets.create!(:from_amount => 3000, :to_amount => nil, :rate => 30)
    # taxable 6000 - 1000 = 5000 -> 3000 * 10 % + 2000 * 30 % = 900
    assert_in_delta 900.0, country.tax_for(6000), 0.01
    # without brackets the flat 20 % rate applies to the same taxable amount
    other = WkPayslipCountry.create!(:country => 'Flatland', :code => 'FL', :active => true, :tax_rate => 20, :tax_allowance => 1000)
    assert_in_delta 1000.0, other.tax_for(6000), 0.01
  end

  test 'manual lines survive a recalculation and change the totals' do
    WkPayrollCalculator.calculate_run(@run)
    payslip = WkPayslip.find_by(:user_id => @employee.id, :period_name => 'Dec 2026')
    gross_before = payslip.gross.to_f
    payslip.lines.create!(:code => 'BONUS', :name => 'Bonus', :kind => 'earning', :basis => 'manual',
                          :amount => 500, :source => 'manual', :sort_order => 500)
    payslip.recalculate_totals!
    assert_in_delta gross_before + 500.0, payslip.reload.gross.to_f, 0.01
    WkPayrollCalculator.calculate_payslip(payslip, @period)
    payslip.reload
    assert_includes payslip.lines.map(&:code), 'BONUS'
    assert_in_delta gross_before + 500.0, payslip.gross.to_f, 0.01
  end

  test 'totals are the sum of the payslip lines' do
    WkPayrollCalculator.calculate_run(@run)
    payslip = WkPayslip.find_by(:user_id => @employee.id, :period_name => 'Dec 2026')
    assert_in_delta payslip.lines.earnings.sum(:amount).to_f, payslip.gross.to_f, 0.01
    assert_in_delta payslip.lines.deductions.sum(:amount).to_f, payslip.deductions.to_f, 0.01
  end

  # A compensation structure lists the whole package: its basic earning is the
  # base, so the run must not add a second base line on top of it.
  test 'a compensation structure supplies the base and is not doubled' do
    employee = create_test_user('pay_struct_emp', false, 'E7002')
    @pack.update!(:active => false) # structure path, not the rule pack
    employee.wk_user.update_column(:fte, 1.0)
    basic = WkCompensationComponent.create!(:code => 'BASIC', :name => 'Basic Salary', :kind => 'earning',
                                            :calculation => 'fixed', :default_amount => 5000, :status => 'active')
    structure = WkCompensationStructure.create!(:code => 'STD', :name => 'Standard', :status => 'active')
    WkCompensationStructureLine.create!(:structure_id => structure.id, :component_id => basic.id, :use => 'yes', :sort_order => 1)
    WkCompensationStructureLine.create!(:structure_id => structure.id, :component_id => @hra.id, :use => 'yes', :sort_order => 2)
    group = WkPayrollGroup.create!(:name => 'Structure group', :active => true, :country_code => 'DE')
    WkPayrollAssignment.create!(:user_id => employee.id, :payroll_group_id => group.id, :effective_from => Date.new(2026, 1, 1))
    WkCompensationRevision.create!(:employee_id => employee.id, :effective_from => Date.new(2026, 1, 1),
                                   :pay_basis => 'monthly', :base_amount => 5000, :currency => 'INR',
                                   :status => 'applied', :structure_id => structure.id)
    WkPayrollCalculator.calculate_run(@run)
    payslip = WkPayslip.find_by(:user_id => employee.id, :period_name => 'Dec 2026')
    assert_not_nil payslip
    codes = payslip.lines.ordered.map(&:code).uniq
    assert_equal %w[BASIC HRA TAX], codes.sort
    assert_not_includes codes, 'BASE'
    assert_equal 6000.0, payslip.gross.to_f
    assert_equal 'INR', payslip.currency
  end
end
