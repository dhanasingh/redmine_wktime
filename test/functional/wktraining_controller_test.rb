require File.expand_path('../../test_helper', __FILE__)

class WktrainingControllerTest < ActionController::TestCase
  def setup
    @admin = users(:users_001)
    @regular = users(:users_002)
    @request.session[:user_id] = @admin.id
    grant_emp_permission(@admin)
  end

  def test_admin_can_view_training_index
    get :index
    assert_response :success
  end

  def test_admin_can_view_admin_tab
    get :index, params: { t_tab: 'admin' }
    assert_response :success
  end

  def test_admin_can_create_course
    assert_difference('WkTraining.count', 1) do
      post :save_course, params: { course_name: 'Security Awareness', course_category: 'Compliance',
                                   course_mandatory: '1', course_active: '1' }
    end
    assert_redirected_to action: 'index', t_tab: 'admin'
    assert WkTraining.find_by(name: 'Security Awareness').is_mandatory
  end

  def test_admin_can_assign_course
    course = WkTraining.create!(name: 'First Aid', active: true)
    assert_difference('WkTrainingAssignment.count', 1) do
      post :assign, params: { training_id: course.id, user_ids: [@regular.id] }
    end
    assert WkTrainingAssignment.exists?(training_id: course.id, user_id: @regular.id)
  end

  def test_non_admin_cannot_create_course
    @request.session[:user_id] = @regular.id
    assert_no_difference('WkTraining.count') do
      post :save_course, params: { course_name: 'Hacked' }
    end
    assert_response :forbidden
  end

  def test_regular_user_sees_only_own_tabs
    @request.session[:user_id] = @regular.id
    get :index, params: { t_tab: 'admin' }
    assert_response :success
    assert_equal 'my', assigns(:training_tab)
  end

  def test_user_can_update_own_assignment
    course = WkTraining.create!(name: 'Data Privacy', active: true)
    assignment = WkTrainingAssignment.create!(training_id: course.id, user_id: @regular.id, status: 'assigned')
    @request.session[:user_id] = @regular.id
    post :update_assignment, params: { assignment_id: assignment.id, assignment_status: 'completed' }
    assert_redirected_to action: 'index', t_tab: 'my'
    assert_equal 'completed', assignment.reload.status
    assert_not_nil assignment.completed_on
  end

  def test_user_cannot_update_another_users_assignment
    course = WkTraining.create!(name: 'Ethics', active: true)
    assignment = WkTrainingAssignment.create!(training_id: course.id, user_id: @admin.id, status: 'assigned')
    @request.session[:user_id] = @regular.id
    post :update_assignment, params: { assignment_id: assignment.id, assignment_status: 'completed' }
    assert_response :forbidden
    assert_equal 'assigned', assignment.reload.status
  end

  def test_cannot_delete_course_with_assignments
    course = WkTraining.create!(name: 'In Use', active: true)
    WkTrainingAssignment.create!(training_id: course.id, user_id: @regular.id, status: 'assigned')
    assert_no_difference('WkTraining.count') do
      delete :destroy_course, params: { id: course.id }
    end
  end

  private

  def grant_emp_permission(user)
    permission = WkPermission.find_or_initialize_by(short_name: 'A_EMP')
    if permission.new_record?
      permission.name = 'ADMIN EMPLOYEE PRIVILEGE'
      permission.modules = 'HR'
      permission.save!
    end
    group = Group.find_or_initialize_by(lastname: 'WkTime Test HR Admins')
    if group.new_record?
      group.type = 'Group'
      group.save!
    end
    group.users << user unless group.users.include?(user)
    WkGroupPermission.find_or_create_by(permission_id: permission.id, group_id: group.id)
  end
end
