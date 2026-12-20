require_relative '../wktime_test_helper'

class AuditLogModelTest < WktimeTestCase
  test 'record! stores the actor, action, employee number and details' do
    employee = create_test_user('audit_emp', false, 'E-AUD-1')
    log = WkHrAuditLog.record!('employee.updated', employee, { :field => 'title' }, @admin)
    log.reload
    assert_equal 'employee.updated', log.action
    assert_equal 'E-AUD-1', log.employee_number
    assert_equal @admin.id, log.user_id
    assert_includes log.details, 'field: title'
  end

  test 'the retention window is 2555 days' do
    assert_equal 2555, WkHrAuditLog::RETENTION_DAYS
    assert_operator WkHrAuditLog.expired_before, :<, Time.current
  end
end

class AuditLogPagesTest < WktimePagesTestCase
  setup do
    ensure_builtin_groups
    @admin = sign_in(create_test_user('audit_admin', true))
    grant_erp_permission(@admin, 'A_EMP')
    @employee = create_test_user('audit_page_emp', false, 'E-AUD-2')
    WkHrAuditLog.record!('holiday.approval_approved', nil, { :title => 'Summer party' }, @admin)
    WkHrAuditLog.record!('employee.updated', @employee, { :field => 'title' }, @admin)
  end

  test 'the audit log page lists the entries with the filters' do
    get '/wkaudit'
    assert_response :success
    assert_includes response.body, 'rhr-topbar'
    assert_includes response.body, 'holiday.approval_approved'
    assert_includes response.body, 'employee.updated'
  end

  test 'the audit log filters by action and employee number' do
    get '/wkaudit', :params => { :action_filter => 'employee.updated' }
    assert_includes response.body, '<td>employee.updated</td>'
    assert_not_includes response.body, '<td>holiday.approval_approved</td>'
    get '/wkaudit', :params => { :employee_number => 'E-AUD-2' }
    assert_includes response.body, '<td>employee.updated</td>'
    assert_not_includes response.body, '<td>holiday.approval_approved</td>'
  end

  test 'a user without the HR permission cannot open the audit log' do
    sign_in(create_test_user('audit_outsider'))
    get '/wkaudit'
    assert_response :forbidden
  end

  test 'deciding a holiday approval writes an audit entry' do
    approval = WkHolidayApproval.create!(:title => 'Summer party', :status => 'pending')
    post "/wkholidayadmin/approvals/#{approval.id}/decide", :params => { :decision => 'approve' }
    assert WkHrAuditLog.exists?(:action => 'holiday.approval_approved')
  end
end
