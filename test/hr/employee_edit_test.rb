require_relative '../wktime_test_helper'

class EmployeeEditTest < WktimePagesTestCase
  setup do
    ensure_builtin_groups
    @admin = sign_in(create_test_user('edit_admin', true))
    grant_erp_permission(@admin, 'A_EMP')
    @employee = create_test_user('edit_emp', false, 'E-EDIT-1')
  end

  test 'the edit page opens the form for the signed in user own record' do
    get "/wkuser/#{@admin.id}/edit"
    assert_response :success
    assert_includes response.body, 'rhr-form'
    assert_includes response.body, 'employee[first_name]'
    assert_includes response.body, 'employee[employee_number]'
  end

  test 'the signed in user can save their own record' do
    patch "/wkuser/#{@admin.id}/save", :params => { :employee => { :first_name => 'Renamed', :preferred_name => 'Ren' } }
    assert_response :redirect
    assert_equal 'Renamed', @admin.reload.firstname
    assert_equal 'Ren', @admin.erpmineuser.reload.preferred_name
  end

  test 'the edit form carries the ERPmine fields, the address block and the attachment uploader' do
    get "/wkuser/#{@employee.id}/edit"
    assert_response :success
    %w[employee[bank_name] employee[bank_code] employee[account_number] employee[tax_id] employee[ss_id]
       employee[retirement_account] employee[state_insurance] employee[birth_date] employee[gender]
       employee[marital_id] employee[emerg_type_id] employee[dept_section_id] employee[perm_location]
       employee[role_id] employee[shift_id] employee[is_schedulable] employee[auto_approve_device]
       employee[allow_multi_device] employee[id1] employee[id2] employee[id3] employee[custom_number1]
       employee[custom_number2] employee[custom_date1] employee[custom_date2] employee[notes]
       employee[legal_entity_id] employee[billing_rate] employee[billing_currency]
       employee[mobile] employee[fax] employee[website] employee[address2] employee[city] employee[state]
       employee[country] employee[pin]].each do |field|
      assert_includes response.body, field
    end
    assert_includes response.body, 'attachments[dummy][file]'
    assert_includes response.body, 'multipart/form-data'
  end

  test 'saving the edit form stores the ERPmine fields and the address fields' do
    patch "/wkuser/#{@employee.id}/save", :params => { :employee => {
      :bank_name => 'Test Bank', :bank_code => 'TB001', :account_number => '111122223333',
      :tax_id => 'TAX-9', :ss_id => 'SS-9', :retirement_account => 'RA-9', :state_insurance => 'SI-9',
      :birth_date => '1990-05-04', :gender => 'F', :id1 => 'A1', :id2 => 'A2', :id3 => 'A3',
      :custom_number1 => '3.5', :custom_number2 => '4.25', :custom_date1 => '2026-02-01',
      :custom_date2 => '2026-03-01', :notes => 'Some notes', :billing_rate => '120', :billing_currency => '€',
      :is_schedulable => '0', :auto_approve_device => '1', :allow_multi_device => '1',
      :mobile => '+49 170 1', :fax => '+49 30 9', :website => 'https://example.com', :address2 => 'Floor 3',
      :city => 'Berlin', :state => 'BE', :country => 'Germany', :pin => '10115'
    } }
    assert_response :redirect
    wk = @employee.erpmineuser.reload
    assert_equal 'Test Bank', wk.bank_name
    assert_equal 'TB001', wk.bank_code
    assert_equal 'xxxxxxxx3333', wk.show_account
    assert_equal 'TAX-9', wk.show_tax
    assert_equal 'SS-9', wk.show_ss
    assert_equal 'RA-9', wk.retirement_account
    assert_equal 'SI-9', wk.state_insurance
    assert_equal Date.parse('1990-05-04'), wk.birth_date
    assert_equal 'F', wk.gender
    assert_equal 'A1', wk.id1
    assert_equal 3.5, wk.custom_number1.to_f
    assert_equal Date.parse('2026-02-01'), wk.custom_date1
    assert_equal 'Some notes', wk.notes
    assert_equal 120.0, wk.billing_rate.to_f
    assert_equal '€', wk.billing_currency
    assert_equal false, wk.is_schedulable
    assert_equal true, wk.auto_approve_device
    assert_equal true, wk.allow_multi_device
    address = wk.address
    assert_equal '+49 170 1', address.mobile
    assert_equal 'Floor 3', address.address2
    assert_equal 'Berlin', address.city
    assert_equal '10115', address.pin
  end

  test 'an attachment uploaded with the edit form is stored on the user' do
    file = Tempfile.new(['wktime_attachment', '.txt'])
    file.write('hello')
    file.rewind
    attachment = Attachment.new(:file => Rack::Test::UploadedFile.new(file.path, 'text/plain'), :author => @admin)
    assert attachment.save, attachment.errors.full_messages.join(', ')
    patch "/wkuser/#{@employee.id}/save", :params => {
      :employee => { :first_name => 'Attach' },
      :container_type => 'Principal',
      :attachments => { '1' => { :token => attachment.token, :description => 'Contract' } }
    }
    assert_response :redirect
    assert_equal 'Attach', @employee.reload.firstname
    assert_equal 1, Attachment.where(:container_type => 'Principal', :container_id => @employee.id).count
  ensure
    file.close if file
  end

  test 'a blank account number keeps the stored value' do
    wk = @employee.erpmineuser
    wk.account_number = '999988887777'
    wk.save!
    patch "/wkuser/#{@employee.id}/save", :params => { :employee => { :bank_name => 'X', :account_number => '' } }
    assert_response :redirect
    assert_equal 'xxxxxxxx7777', wk.reload.show_account
  end

  test 'terminating without a termination form is refused, not a server error' do
    post "/wkuser/#{@employee.id}/terminate"
    assert_response :redirect
    assert_nil @employee.erpmineuser.reload.termination_date
  end

  def with_plugin_settings(values)
    previous = Setting.plugin_redmine_wktime
    Setting.plugin_redmine_wktime = (previous || {}).merge(values)
    yield
  ensure
    Setting.plugin_redmine_wktime = previous || {}
  end

  def attendance_settings(clock)
    { 'wktime_attendance_clock' => clock, 'wktime_enable_clock_in_out' => '1',
      'wktime_enable_attendance_module' => '1' }
  end

  test 'the legacy ERPmine header clock is the default and the HR dock is left out' do
    punch = WkAttendance.new(:user_id => @admin.id, :start_time => Time.current.beginning_of_day + 8.hours,
                             :end_time => Time.current.beginning_of_day + 17.hours, :hours => 8.5)
    punch.save(:validate => false)
    with_plugin_settings(attendance_settings(nil)) do
      get "/wkuser/#{@admin.id}"
      assert_response :success
      assert_includes response.body, 'clockINOUT'
      assert_not_includes response.body, 'rhr-dock'
    end
  end

  test 'the modern clock shows the HR dock and drops the legacy header clock' do
    with_plugin_settings(attendance_settings('modern')) do
      get "/wkuser/#{@admin.id}"
      assert_response :success
      assert_includes response.body, 'rhr-dock'
      assert_includes response.body, 'Not clocked in'
      assert_not_includes response.body, 'clockINOUT'
    end
  end

  test 'the both setting shows the legacy header clock and the HR dock together' do
    with_plugin_settings(attendance_settings('both')) do
      get "/wkuser/#{@admin.id}"
      assert_response :success
      assert_includes response.body, 'clockINOUT'
      assert_includes response.body, 'rhr-dock'
    end
  end

  test 'the top clock click leaves an open punch that the dock then shows' do
    with_plugin_settings(attendance_settings('modern')) do
      post '/wkbase/update_clockinout', :params => { :startdate => Time.current.to_s, :str => 'start', :offSet => '0' },
           :headers => { 'Accept' => 'text/plain' }
      assert_response :success
      assert WkAttendance.where(:user_id => @admin.id, :end_time => nil).exists?, 'the top clock must leave an open punch'
      get "/wkuser/#{@admin.id}"
      assert_response :success
      assert_includes response.body, 'Clocked in'
      assert_not_includes response.body, 'Not clocked in'
    end
  end

  test 'the UI preferences page offers the clock choice and a block heading per section' do
    get '/settings/plugin/redmine_wktime'
    assert_response :success
    assert_includes response.body, 'settings[wktime_attendance_clock]'
    ['Employee directory', 'Dashboards', 'Display', 'Attendance clock', 'Navigation', 'Webhooks'].each do |heading|
      assert_includes response.body, heading
    end
  end

  test 'the profile page loads its direct reports in one query, not one per report' do
    3.times { |i| create_test_user("edit_report#{i}", false, "E-EDIT-R#{i}").update_column(:parent_id, @admin.id) }
    pos = WkCrmEnumeration.create!(:enum_type => 'PS', :name => 'Profile Engineer', :active => true, :position => 1)
    WkUser.where(:user_id => @admin.id).update_all(:position_id => pos.id)

    queries = []
    callback = lambda { |_name, _start, _finish, _id, payload| queries << payload[:sql] unless payload[:name] == 'SCHEMA' }
    ActiveSupport::Notifications.subscribed(callback, 'sql.active_record') do
      get "/wkuser/#{@admin.id}"
    end
    assert_response :success
    assert_includes response.body, 'edit_report0'
    wk_user_reads = queries.count { |q| q.include?('FROM "wk_users"') }
    assert_operator wk_user_reads, :<=, 2, "wk_users was read #{wk_user_reads} times"
  end

  test 'query values are bound, not interpolated' do
    assert_includes Wktime.getUserGrp(@admin.id), Group.find_by(:lastname => 'WkTime Test A_EMP').id
    assert_empty Wktime.getUserGrp("#{@admin.id + 1} OR 1=1")
    contact = WkCrmContact.new(:first_name => 'Ada', :last_name => 'Lovelace')
    assert_equal 'Ada Lovelace', contact.name
    assert_equal 'Ada L.', contact.name(:firstname_lastinitial)
    assert_equal 'Ada', contact.name(:first_name)
  end
end
