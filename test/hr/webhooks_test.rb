require_relative '../wktime_test_helper'

class WebhooksPagesTest < WktimePagesTestCase
  setup do
    ensure_builtin_groups
    @admin = sign_in(create_test_user('webhook_admin', true))
    grant_erp_permission(@admin, 'A_EMP')
  end

  test 'the index shows the empty state and the signature hint' do
    get '/wkwebhooks'
    assert_response :success
    assert_includes response.body, 'No webhooks yet.'
    assert_includes response.body, 'Each delivery is a JSON POST signed with HMAC-SHA256'
    assert_includes response.body, 'Recent deliveries'
  end

  test 'the index warns when webhooks are turned off' do
    WkSetting.where(:name => 'wktime_hr_webhooks_enabled').delete_all
    get '/wkwebhooks'
    assert_includes response.body, 'Webhooks are turned off in the HR settings; events are not queued.'
  end

  test 'the new page lists the five events' do
    get '/wkwebhooks/new'
    assert_response :success
    WkHrWebhook::EVENTS.each_key { |e| assert_includes response.body, e }
    assert_includes response.body, 'Stored encrypted and never shown again'
  end

  test 'creating a webhook stores only known events' do
    post '/wkwebhooks', :params => { :webhook => { :name => 'Payroll feed', :url => 'https://example.com/hook',
                                                   :secret => 's3cret', :active => '1',
                                                   :events => ['', 'employee.hired', 'bogus.event'] } }
    assert_response :redirect
    webhook = WkHrWebhook.find_by(:name => 'Payroll feed')
    assert_not_nil webhook
    assert_equal ['employee.hired'], webhook.event_list
    assert webhook.active?
  end

  test 'a non https url is rejected' do
    post '/wkwebhooks', :params => { :webhook => { :name => 'Plain', :url => 'http://example.com/hook',
                                                   :secret => 's3cret', :events => ['employee.hired'] } }
    assert_response :success
    assert_nil WkHrWebhook.find_by(:name => 'Plain')
  end

  test 'the signature is an hmac of timestamp and body' do
    sig = WkHrWebhook.sign('key', '1700000000', '{"event":"employee.hired"}')
    assert_equal 64, sig.length
    assert_equal sig, WkHrWebhook.sign('key', '1700000000', '{"event":"employee.hired"}')
    assert_not_equal sig, WkHrWebhook.sign('other', '1700000000', '{"event":"employee.hired"}')
  end

  test 'events are queued only when the switch is on and the webhook subscribes' do
    webhook = WkHrWebhook.create!(:name => 'Queue feed', :url => 'https://example.com/q', :secret => 'k',
                                  :events => "employee.hired\nemployee.rehired", :active => true)
    employee = WkUser.create!(:user_id => create_test_user('hook_emp', false).id, :employee_id => 'E-WH-1')
    WkHrWebhook.queue('employee.hired', employee)
    assert_equal 0, webhook.deliveries.count
    WkSetting.create!(:name => 'wktime_hr_webhooks_enabled', :value => '1')
    WkHrWebhook.queue('employee.hired', employee)
    WkHrWebhook.queue('employee.updated', employee)
    assert_equal 1, webhook.deliveries.count
    delivery = webhook.deliveries.first
    assert_includes delivery.payload, 'employee.hired'
    assert_equal 'E-WH-1', delivery.employee_number
  end

  test 'deleting a webhook removes its deliveries' do
    webhook = WkHrWebhook.create!(:name => 'Going', :url => 'https://example.com/g', :secret => 'k',
                                  :events => 'employee.hired', :active => true)
    webhook.deliveries.create!(:event => 'employee.hired')
    delete "/wkwebhooks/#{webhook.id}"
    assert_response :redirect
    assert_nil WkHrWebhook.find_by(:id => webhook.id)
    assert_equal 0, WkHrWebhookDelivery.where(:webhook_id => webhook.id).count
  end
end
