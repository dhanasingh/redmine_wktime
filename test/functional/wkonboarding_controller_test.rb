require File.expand_path('../../test_helper', __FILE__)

class WkonboardingControllerTest < ActionController::TestCase
  def setup
    @admin = users(:users_001)
    @regular = users(:users_002)
    @request.session[:user_id] = @regular.id
  end

  def test_user_can_view_own_checklist
    get :index
    assert_response :success
  end

  def test_user_cannot_view_another_users_checklist
    get :index, params: { user_id: @admin.id }
    assert_response :forbidden
  end

  def test_admin_can_view_another_users_checklist
    grant_emp_permission(@admin)
    @request.session[:user_id] = @admin.id
    get :index, params: { user_id: @regular.id }
    assert_response :success
  end

  def test_user_can_toggle_own_task
    task = WkOnboardingTask.create!(user_id: @regular.id, name: 'Sign handbook', status: 'pending')
    post :toggle, params: { task_id: task.id }
    assert_redirected_to action: 'index', user_id: @regular.id
    assert_equal 'completed', task.reload.status
  end

  def test_user_cannot_toggle_another_users_task
    task = WkOnboardingTask.create!(user_id: @admin.id, name: 'Admin task', status: 'pending')
    post :toggle, params: { task_id: task.id }
    assert_response :forbidden
    assert_equal 'pending', task.reload.status
  end

  def test_only_admin_can_add_task
    assert_no_difference('WkOnboardingTask.count') do
      post :save, params: { task_name: 'Should fail' }
    end
    assert_response :forbidden
  end

  def test_admin_can_add_task
    grant_emp_permission(@admin)
    @request.session[:user_id] = @admin.id
    assert_difference('WkOnboardingTask.count', 1) do
      post :save, params: { task_name: 'Collect ID proof', task_category: 'HR' }
    end
    assert WkOnboardingTask.exists?(name: 'Collect ID proof', user_id: @admin.id)
  end

  def test_seed_from_template_creates_tasks
    grant_emp_permission(@admin)
    @request.session[:user_id] = @admin.id
    Setting.plugin_redmine_wktime = (Setting.plugin_redmine_wktime || {}).merge(
      'wktime_onboarding_template' => "Collect ID|HR\nSet up laptop|IT"
    )
    assert_difference('WkOnboardingTask.count', 2) do
      post :seed_template
    end
    assert WkOnboardingTask.exists?(name: 'Collect ID', category: 'HR')
    assert WkOnboardingTask.exists?(name: 'Set up laptop', category: 'IT')
  end

  private

  def grant_emp_permission(user)
    permission = WkPermission.find_or_initialize_by(short_name: 'A_EMP')
    if permission.new_record?
      permission.name = 'ADMIN EMPLOYEE PRIVILEGE'
      permission.modules = 'HR'
      permission.save!
    end
    group = Group.find_or_initialize_by(lastname: 'WkTime Test HR Admins OB')
    if group.new_record?
      group.type = 'Group'
      group.save!
    end
    group.users << user unless group.users.include?(user)
    WkGroupPermission.find_or_create_by(permission_id: permission.id, group_id: group.id)
  end
end
