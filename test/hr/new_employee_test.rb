require_relative '../wktime_test_helper'

class NewEmployeeTest < WktimePagesTestCase
  setup do
    ensure_builtin_groups
    @admin = sign_in(create_test_user('newemp_admin', true))
    grant_erp_permission(@admin, 'A_EMP')
  end

  test 'the new employee page carries every scraped field' do
    get '/wkuser/new'
    assert_response :success
    %w[employee[employee_number] employee[first_name] employee[last_name] employee[preferred_name]
       employee[work_email] employee[work_phone] employee[user_id] employee[hire_date] employee[department_id]
       employee[position_id] employee[location_id] employee[manager_id] employee[employment_type] employee[fte]
       employee[job_grade_id] employee[cost_center_id] employee[probation_end_date] employee[contract_end_date]
       employee[personal_email] employee[personal_phone] employee[home_address] employee[emergency_contact]].each do |field|
      assert_includes response.body, field
    end
    %w[Identity Employment Key\ dates Personal\ details].each { |legend| assert_includes response.body, legend }
  end

  test 'creating an employee makes the user and the employee record' do
    post '/wkuser/create', :params => { :employee => { :employee_number => 'E-NEW-1', :first_name => 'Ada',
                                                       :last_name => 'Lovelace', :preferred_name => 'Ada',
                                                       :work_email => 'ada@example.com', :work_phone => '+49 30 1',
                                                       :hire_date => '2026-01-05', :fte => '0.8',
                                                       :employment_type => 'full_time',
                                                       :personal_email => 'ada.home@example.com',
                                                       :personal_phone => '+49 30 2',
                                                       :home_address => 'Street 1', :emergency_contact => 'Charles' } }
    assert_response :redirect
    wk = WkUser.find_by(:employee_id => 'E-NEW-1')
    assert_not_nil wk
    user = User.find_by(:id => wk.user_id)
    assert_equal 'Ada', user.firstname
    assert_equal 'ada@example.com', user.mail
    assert_equal 0.8, wk.fte.to_f
    assert_equal 'Ada', wk.preferred_name
    assert_equal Date.parse('2026-01-05'), wk.join_date
    assert_equal 'Charles', wk.emergency_contact
    wk.save_address if wk.address.nil?
    assert_equal '+49 30 1', wk.reload.address.work_phone
    assert_equal 'ada.home@example.com', wk.address.email
  end

  test 'an employee number already in use is refused' do
    create_test_user('newemp_dup', false, 'E-DUP-1')
    post '/wkuser/create', :params => { :employee => { :employee_number => 'E-DUP-1', :first_name => 'Dup',
                                                       :last_name => 'Person', :work_email => 'dup@example.com' } }
    assert_response :success
    assert_includes response.body, 'already in use'
    assert_equal 1, WkUser.where(:employee_id => 'E-DUP-1').count
  end

  test 'a missing work e-mail is refused' do
    post '/wkuser/create', :params => { :employee => { :employee_number => 'E-NEW-2', :first_name => 'No',
                                                       :last_name => 'Mail', :work_email => '' } }
    assert_response :success
    assert_nil WkUser.find_by(:employee_id => 'E-NEW-2')
  end

  test 'an existing redmine login can be attached to the employee' do
    login_user = User.new(:login => 'newemp_login', :firstname => 'Login', :lastname => 'User',
                          :mail => 'newemp_login@example.com', :status => User::STATUS_ACTIVE,
                          :language => Setting.default_language)
    login_user.save(:validate => false)
    post '/wkuser/create', :params => { :employee => { :employee_number => 'E-NEW-3', :first_name => 'Linked',
                                                       :last_name => 'Person', :work_email => 'linked@example.com',
                                                       :user_id => login_user.id } }
    assert_response :redirect
    wk = WkUser.find_by(:employee_id => 'E-NEW-3')
    assert_equal login_user.id, wk.user_id
  end

  test 'a plain user cannot open the new employee page' do
    user = sign_in(create_test_user('newemp_plain', false))
    user.instance_variable_set(:@wktime_erp_permissions, nil)
    get '/wkuser/new'
    assert_response :forbidden
  end
end
