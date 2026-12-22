require_relative '../wktime_test_helper'

class OnboardingChecklistsPagesTest < WktimePagesTestCase
  setup do
    ensure_builtin_groups
    @admin = sign_in(create_test_user('onb_admin', true))
    grant_erp_permission(@admin, 'A_EMP')
    @task1 = WkOnboardingTask.create!(:user_id => @admin.id, :name => 'Complete profile', :category => 'HR',
                                      :status => 'completed', :position => 1)
    @task2 = WkOnboardingTask.create!(:user_id => @admin.id, :name => 'IT equipment', :category => 'IT',
                                      :status => 'pending', :position => 2)
  end

  test 'the checklists page lists the employee with the progress' do
    get '/wkonboarding/checklists'
    assert_response :success
    assert_includes response.body, 'rhr-topbar'
    assert_includes response.body, @admin.name
    assert_includes response.body, '50%'
    assert_includes response.body, '(1/2)'
  end

  test 'the employee checklist shows the tasks' do
    get "/wkonboarding/checklists/#{@admin.id}"
    assert_response :success
    assert_includes response.body, 'Complete profile'
    assert_includes response.body, 'IT equipment'
  end

  test 'an unknown employee checklist is refused' do
    get '/wkonboarding/checklists/999999999'
    assert_response :forbidden
  end

  test 'cancelling a checklist marks every open task cancelled and keeps the done ones' do
    post "/wkonboarding/checklists/#{@admin.id}/cancel"
    assert_response :redirect
    assert_equal 'completed', @task1.reload.status
    assert_equal 'cancelled', @task2.reload.status
    assert WkHrAuditLog.where(:action => 'onboarding.checklist_cancelled').exists?
  end

  test 'the checklist shows the task owner, or Unassigned when there is none' do
    @task2.update!(:owner => 'Hana Okafor')
    get "/wkonboarding/checklists/#{@admin.id}"
    assert_response :success
    assert_includes response.body, 'Owner: Hana Okafor'
    assert_includes response.body, 'Owner: Unassigned'
  end

  test 'a new task can be added with an owner' do
    post "/wkonboarding/save", :params => { :user_id => @admin.id, :task_name => 'Badge', :task_owner => 'Marco Rossi' }
    assert_response :redirect
    task = WkOnboardingTask.find_by(:user_id => @admin.id, :name => 'Badge')
    assert_not_nil task
    assert_equal 'Marco Rossi', task.owner
  end
end
