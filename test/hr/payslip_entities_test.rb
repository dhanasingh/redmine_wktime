require_relative '../wktime_test_helper'

class PayslipEntitiesPagesTest < WktimePagesTestCase
  setup do
    ensure_builtin_groups
    @admin = sign_in(create_test_user('entity_admin', true))
    grant_erp_permission(@admin, 'A_EMP')
  end

  test 'the entities page lists the tabs and empty table' do
    get '/wkpayrolladmin/entities'
    assert_response :success
    assert_includes response.body, 'Legal entities'
    assert_includes response.body, 'Payslip reference pattern'
    assert_includes response.body, 'rhr-tabs'
  end

  test 'the new page carries every scraped field' do
    get '/wkpayrolladmin/entities/new'
    assert_response :success
    ['entity[name]', 'entity[legal_name]', 'entity[code]', 'entity[country_code]', 'entity[region_code]',
     'entity[default_currency]', 'entity[address]', 'entity[registration]', 'entity[contact_email]',
     'entity[contact_phone]', 'entity[reference_pattern]', 'entity[fiscal_year_start_month]', 'logo',
     'entity[status]'].each do |field|
      assert_includes response.body, field
    end
    assert_includes response.body, 'One per line as &quot;Label = value&quot;'
  end

  test 'creating an entity stores the fields and defaults' do
    post '/wkpayrolladmin/entities', :params => { :entity => { :name => 'RedmineKit Demo GmbH',
                                                                :legal_name => 'RedmineKit Demo Gesellschaft mbH',
                                                                :code => 'RKDE', :country_code => 'de',
                                                                :region_code => 'BY', :default_currency => 'eur',
                                                                :address => "Street 1\nCity",
                                                                :registration => 'Company number = 01234567',
                                                                :contact_email => 'payroll@example.com',
                                                                :contact_phone => '+49 30 1234',
                                                                :reference_pattern => '{ENTITY}-{YYYY}{MM}-{NUMBER:6}',
                                                                :fiscal_year_start_month => '1', :status => 'active' } }
    assert_response :redirect
    entity = WkPayslipEntity.find_by(:code => 'RKDE')
    assert_not_nil entity
    assert_equal 'DE', entity.country_code
    assert_equal 'EUR', entity.default_currency
    assert_equal 1, entity.fiscal_year_start_month
    assert entity.active?
  end

  test 'the payslip reference pattern is required' do
    post '/wkpayrolladmin/entities', :params => { :entity => { :name => 'No pattern', :code => 'NOPAT' } }
    assert_response :success
    assert_nil WkPayslipEntity.find_by(:code => 'NOPAT')
  end

  test 'a code with a space is rejected' do
    post '/wkpayrolladmin/entities', :params => { :entity => { :name => 'Bad code', :code => 'BAD CODE',
                                                               :reference_pattern => '{ENTITY}' } }
    assert_response :success
    assert_nil WkPayslipEntity.find_by(:name => 'Bad code')
  end

  test 'an out of range financial year month falls back to January' do
    post '/wkpayrolladmin/entities', :params => { :entity => { :name => 'Month fallback', :code => 'MFB',
                                                               :reference_pattern => '{ENTITY}',
                                                               :fiscal_year_start_month => '13' } }
    entity = WkPayslipEntity.find_by(:code => 'MFB')
    assert_equal 1, entity.fiscal_year_start_month
  end

  test 'the list shows the stored entity' do
    WkPayslipEntity.create!(:name => 'RedmineKit Demo GmbH', :code => 'RKDE', :country_code => 'DE',
                            :default_currency => 'EUR', :reference_pattern => '{ENTITY}-{YYYY}{MM}-{NUMBER:6}')
    get '/wkpayrolladmin/entities'
    assert_includes response.body, 'RedmineKit Demo GmbH'
    assert_includes response.body, '<code>RKDE</code>'
    assert_includes response.body, 'rhr-pill--success'
  end

  test 'deleting an entity removes it' do
    entity = WkPayslipEntity.create!(:name => 'Gone', :code => 'GONE', :reference_pattern => '{ENTITY}')
    delete "/wkpayrolladmin/entities/#{entity.id}"
    assert_response :redirect
    assert_nil WkPayslipEntity.find_by(:id => entity.id)
  end
end
