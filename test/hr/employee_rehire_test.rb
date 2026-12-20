require_relative '../wktime_test_helper'

class EmployeeRehirePagesTest < WktimePagesTestCase
  setup do
    ensure_builtin_groups
    @admin = sign_in(create_test_user('rehire_admin', true))
    grant_erp_permission(@admin, 'A_EMP')
    @employee = create_test_user('rehire_emp', false, 'E-REH-1')
    wk = @employee.erpmineuser
    wk.termination_date = Date.current - 30
    wk.save(:validate => false)
  end

  test 'the rehire form renders for a terminated employee' do
    get "/wkuser/#{@employee.id}/rehire"
    assert_response :success
    assert_includes response.body, 'rhr-topbar'
    assert_includes response.body, 'rehire[effective_from]'
  end

  test 'rehiring clears the termination date and writes an audit entry' do
    post "/wkuser/#{@employee.id}/rehire", :params => { :rehire => { :join_date => Date.current.to_s } }
    assert_response :redirect
    wk = @employee.erpmineuser.reload
    assert_nil wk.termination_date
    assert_equal Date.current, wk.join_date
    assert WkHrAuditLog.exists?(:action => 'employee.rehired')
  end
end
