require_relative 'crm_test_helper'
require_relative '../../app/views/wkreport/report_sales_funnel'

class CrmSalesFunnelTest < CrmTestCase
  setup do
    @stage_a = WkCrmEnumeration.create!(:enum_type => 'SS', :name => 'Funnel Qualification')
    @stage_b = WkCrmEnumeration.create!(:enum_type => 'SS', :name => 'Funnel Proposal')
    @account = create_crm_account('Funnel Account')
    @other = create_crm_account('Funnel Other Account')
    @from = Date.new(2026, 12, 1)
    @to = Date.new(2026, 12, 31)
    @opp_a = funnel_opportunity('Funnel A', 1000, 50, Date.new(2026, 12, 10), @account, @stage_a)
    @opp_b = funnel_opportunity('Funnel B', 2000, 100, Date.new(2026, 12, 20), @other, @stage_b)
  end

  def funnel_opportunity(name, amount, probability, close_date, account, stage)
    opportunity = save_crm(WkOpportunity.new(:name => name, :amount => amount, :probability => probability,
                                             :currency => 'USD', :close_date => close_date,
                                             :parent_type => 'WkAccount', :parent_id => account.id,
                                             :assigned_user_id => @admin.id, :created_by_user_id => @admin.id))
    WkStatus.create!(:status_for_type => 'WkOpportunity', :status_for_id => opportunity.id,
                     :status => stage.id.to_s, :status_date => Time.current)
    opportunity
  end

  def report
    Object.new.extend(ReportSalesFunnel)
  end

  test 'the funnel groups the opportunities by sales stage' do
    data = report.calcReportData(nil, nil, nil, @from, @to)
    assert_equal 2, data[:total_count]
    assert_equal 3000.0, data[:total_amount]
    assert_equal 2500.0, data[:total_weighted]
    stage_a = data[:rows].find { |row| row[:stage] == @stage_a.id }
    assert_equal 1, stage_a[:count]
    assert_equal 1000.0, stage_a[:amount]
    assert_equal 500.0, stage_a[:weighted]
  end

  test 'opportunities outside the date range are left out' do
    funnel_opportunity('Funnel Late', 9000, 100, Date.new(2027, 1, 5), @account, @stage_a)
    data = report.calcReportData(nil, nil, nil, @from, @to)
    assert_equal 2, data[:total_count]
    assert_equal 3000.0, data[:total_amount]
  end

  test 'the funnel can be narrowed to one account' do
    data = report.calcReportData(nil, nil, @other.id, @from, @to)
    assert_equal 1, data[:total_count]
    assert_equal 2000.0, data[:total_amount]
  end

  test 'the export carries one row per stage with the weighted amount' do
    data = report.getExportData(nil, nil, nil, @from, @to)
    assert_equal 2, data[:data].size
    row = data[:data].find { |entry| entry[:stage] == @stage_b.name }
    assert_equal 1, row[:count]
    assert_equal '2000.00', row[:amount]
    assert_equal '2000.00', row[:weighted]
  end
end

class CrmSalesFunnelPagesTest < WktimePagesTestCase
  setup do
    ensure_builtin_groups
    @reader = sign_in(create_test_user('crm_funnel_reader'))
    grant_erp_permission(@reader, 'B_CRM_PRVLG', 'CRM')
    grant_erp_permission(@reader, 'V_REPORT', 'CRM')
    settings = Setting.plugin_redmine_wktime.to_h
    Setting.plugin_redmine_wktime = settings.merge('wktime_enable_crm_module' => '1')
    @stage = WkCrmEnumeration.create!(:enum_type => 'SS', :name => 'Funnel Web Stage')
    account = WkAccount.new(:name => 'Funnel Web Account', :account_type => 'A', :assigned_user_id => @reader.id)
    account.save(:validate => false)
    opportunity = WkOpportunity.new(:name => 'Funnel Web Opp', :amount => 400, :probability => 25,
                                    :currency => 'USD', :close_date => Date.current,
                                    :parent_type => 'WkAccount', :parent_id => account.id,
                                    :assigned_user_id => @reader.id, :created_by_user_id => @reader.id)
    opportunity.save(:validate => false)
    WkStatus.create!(:status_for_type => 'WkOpportunity', :status_for_id => opportunity.id,
                     :status => @stage.id.to_s, :status_date => Time.current)
  end

  test 'the sales funnel report is offered on the report page for a CRM user' do
    get '/wkreport'
    assert_response :success
    assert_includes response.body, 'report_sales_funnel_web'
  end

  test 'the sales funnel report renders for a CRM user' do
    get '/wkreport', :params => { :report_type => 'report_sales_funnel_web', :period_type => 'custom',
                                 :from => Date.current.strftime('%Y-%m-%d'),
                                 :to => Date.current.strftime('%Y-%m-%d') }
    assert_response :success
    assert_includes response.body, 'Funnel Web Stage'
    assert_includes response.body, '400.00'
  end
end
