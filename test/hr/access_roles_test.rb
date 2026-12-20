require_relative '../wktime_test_helper'

class AccessRolesPagesTest < WktimePagesTestCase
  setup do
    ensure_builtin_groups
    @admin = sign_in(create_test_user('access_admin', true))
    grant_erp_permission(@admin, 'A_EMP')
  end

  test 'the access page renders who has access' do
    role = WkHrRole.create!(:name => 'Reader', :permissions => 'View the audit log')
    WkHrRoleAssignment.create!(:role_id => role.id, :user_id => @admin.id, :scope => 'all')
    get '/wkaccess'
    assert_response :success
    assert_includes response.body, 'Who has access'
    assert_includes response.body, 'Whole organization'
    assert_includes response.body, 'Always'
    assert_includes response.body, 'rhr-topbar'
  end

  test 'the new role page lists the permission catalogue' do
    get '/wkaccess/roles/new'
    assert_response :success
    assert_includes response.body, 'View the directory (name, position, department, work contact)'
    assert_includes response.body, 'View executive analytics'
  end

  test 'creating a role stores the selected permissions' do
    post '/wkaccess/roles', :params => { :role => { :name => 'HR Viewer', :description => 'read only' },
                                         :permissions => ['View the audit log', 'View HR reports (within the granted scope)'] }
    assert_response :redirect
    role = WkHrRole.find_by(:name => 'HR Viewer')
    assert_not_nil role
    assert_equal 2, role.permission_list.size
    assert role.grants?('View the audit log')
    assert_not role.grants?('Manage HR access')
  end

  test 'the edit role page renders the stored role' do
    role = WkHrRole.create!(:name => 'Editor', :permissions => 'Manage HR access')
    get "/wkaccess/roles/#{role.id}/edit"
    assert_response :success
    assert_includes response.body, 'Editor'
    assert_includes response.body, 'Manage HR access'
  end

  test 'access is granted and revoked' do
    role = WkHrRole.create!(:name => 'Auditor', :permissions => 'View the audit log')
    user = create_test_user('access_grantee', false)
    post '/wkaccess/assignments', :params => { :assignment => { :role_id => role.id, :user_id => user.id, :scope => 'all' } }
    assert_response :redirect
    assignment = WkHrRoleAssignment.where(:role_id => role.id, :user_id => user.id).first
    assert_not_nil assignment
    delete "/wkaccess/assignments/#{assignment.id}"
    assert_response :redirect
    assert_nil WkHrRoleAssignment.find_by(:id => assignment.id)
  end

  test 'granting access requires a user or a group' do
    role = WkHrRole.create!(:name => 'Nobody', :permissions => 'View the audit log')
    post '/wkaccess/assignments', :params => { :assignment => { :role_id => role.id, :scope => 'all' } }
    assert_response :redirect
    assert_equal 0, WkHrRoleAssignment.where(:role_id => role.id).count
  end

  test 'an unknown scope falls back to the whole organization scope' do
    role = WkHrRole.create!(:name => 'Scoped', :permissions => 'View the audit log')
    post '/wkaccess/assignments', :params => { :assignment => { :role_id => role.id, :user_id => @admin.id, :scope => 'bogus' } }
    assignment = WkHrRoleAssignment.where(:role_id => role.id).first
    assert_equal 'all', assignment.scope
  end

  test 'a role save is written to the audit log' do
    before = WkHrAuditLog.count
    post '/wkaccess/roles', :params => { :role => { :name => 'Logged Role' }, :permissions => ['View the audit log'] }
    assert_equal before + 1, WkHrAuditLog.count
    assert_equal 'access.role_saved', WkHrAuditLog.order(:id).last.action
  end
end

class AccessRolesPermissionTest < WktimePagesTestCase
  test 'a user without the employee permission is refused' do
    ensure_builtin_groups
    user = sign_in(create_test_user('access_nobody', false))
    user.instance_variable_set(:@wktime_erp_permissions, nil)
    get '/wkaccess'
    assert_response :forbidden
  end
end
