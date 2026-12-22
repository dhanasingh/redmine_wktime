require_relative '../wktime_test_helper'

# Payslips over the API: list, read, create, update, delete, reissue, withdraw
# and the manual lines. JSON, API key auth, the same permission gate as the HTML
# page (A_EMP / A_ATTEND).
class PayslipApiTest < WktimePagesTestCase
  setup do
    ensure_builtin_groups
    @previous_rest_api = Setting.rest_api_enabled
    Setting.rest_api_enabled = '1'
    @admin = create_test_user('payslip_api_admin', true)
    @employee = create_test_user('payslip_api_emp')
    grant_erp_permission(@admin, 'A_EMP')
    @payslip = WkPayslip.create!(:user_id => @employee.id, :period_name => '2026-07', :gross => 1000,
                                 :deductions => 100, :net => 900, :status => 'issued', :issued_on => Date.new(2026, 7, 31))
  end

  teardown do
    Setting.rest_api_enabled = @previous_rest_api
  end

  def api_get(path)
    get path, :headers => { 'X-Redmine-API-Key' => @admin.api_key }
  end

  def api_json(method, path, payload = nil)
    headers = { 'X-Redmine-API-Key' => @admin.api_key, 'Content-Type' => 'application/json' }
    if payload
      send(method, path, :params => payload.to_json, :headers => headers)
    else
      send(method, path, :headers => headers)
    end
  end

  test 'the payslips list is available as JSON' do
    api_get '/wkpayrolladmin/payslips.json'
    assert_response :success
    body = JSON.parse(response.body)
    assert body['payslips'].is_a?(Array)
    entry = body['payslips'].find { |p| p['id'] == @payslip.id }
    assert_not_nil entry
    assert_equal 900.0, entry['net']
    assert_equal '2026-07', entry['period']
  end

  test 'one payslip is available as JSON with its lines' do
    WkPayslipLine.create!(:payslip_id => @payslip.id, :code => 'BASIC', :name => 'Basic', :kind => 'earning',
                          :basis => 'manual', :amount => 1000, :source => 'manual')
    api_get "/wkpayrolladmin/payslips/#{@payslip.id}.json"
    assert_response :success
    body = JSON.parse(response.body)
    assert_equal @payslip.id, body['payslip']['id']
    assert_equal 1, body['payslip']['lines'].size
    assert_equal 'BASIC', body['payslip']['lines'].first['code']
  end

  test 'a payslip is created over the API and the net is computed' do
    api_json :post, '/wkpayrolladmin/payslips.json',
             :payslip => { :user_id => @employee.id, :period_name => '2026-08', :gross => 500,
                           :deductions => 50, :status => 'draft' }
    assert_response :created
    body = JSON.parse(response.body)
    assert_equal '2026-08', body['payslip']['period']
    assert_equal 450.0, body['payslip']['net']
  end

  test 'a payslip is updated over the API' do
    api_json :put, "/wkpayrolladmin/payslips/#{@payslip.id}.json",
             :payslip => { :user_id => @employee.id, :period_name => '2026-07', :gross => 1200,
                           :deductions => 100, :status => 'issued' }
    assert_response :success
    assert_equal 1100.0, JSON.parse(response.body)['payslip']['net']
  end

  test 'a payslip is deleted over the API' do
    api_json :delete, "/wkpayrolladmin/payslips/#{@payslip.id}.json"
    assert_response :no_content
    assert_nil WkPayslip.find_by(:id => @payslip.id)
  end

  test 'reissue creates a new revision and marks the old one replaced' do
    api_json :post, "/wkpayrolladmin/payslips/#{@payslip.id}/reissue.json", :reason => 'Correction'
    assert_response :success
    body = JSON.parse(response.body)
    new_id = body['payslip']['id']
    assert_not_equal @payslip.id, new_id
    assert_equal 2, body['payslip']['revision'].to_i
    assert_equal 'superseded', WkPayslip.find(@payslip.id).status
    assert_equal @payslip.id, WkPayslip.find(new_id).revision_of_id
    assert_equal 2, WkPayslip.find(@payslip.id).revisions.size
    api_json :post, "/wkpayrolladmin/payslips/#{new_id}/withdraw.json", :reason => 'Wrong period'
    assert_response :success
    assert_equal 'withdrawn', WkPayslip.find(new_id).status
  end

  test 'a manual line is added and removed over the API and the totals follow' do
    base = WkPayslipLine.create!(:payslip_id => @payslip.id, :code => 'BASIC', :name => 'Basic', :kind => 'earning',
                                 :basis => 'manual', :amount => 1000, :source => 'manual')
    @payslip.recalculate_totals!
    api_json :post, "/wkpayrolladmin/payslips/#{@payslip.id}/lines.json",
             :line => { :code => 'BONUS', :name => 'Bonus', :kind => 'earning', :amount => 200 }
    assert_response :success
    body = JSON.parse(response.body)
    assert_equal 1200.0, body['payslip']['gross'].to_f
    line = WkPayslipLine.find_by(:payslip_id => @payslip.id, :code => 'BONUS')
    api_json :delete, "/wkpayrolladmin/payslip_lines/#{line.id}.json"
    assert_response :success
    assert_equal 1000.0, JSON.parse(response.body)['payslip']['gross'].to_f
  end

  test 'the API needs a user with the payroll permission' do
    get '/wkpayrolladmin/payslips.json', :headers => { 'X-Redmine-API-Key' => @employee.api_key }
    assert_response :forbidden
  end
end
