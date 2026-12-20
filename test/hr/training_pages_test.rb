require_relative '../wktime_test_helper'

class TrainingPagesTest < WktimePagesTestCase
  setup do
    ensure_builtin_groups
    @admin = sign_in(create_test_user('train_admin', true))
    grant_erp_permission(@admin, 'A_EMP')
    @course = WkTraining.create!(:name => 'Security Awareness', :category => 'Compliance', :is_mandatory => true,
                                 :duration_hours => 1.5, :active => true)
    @assignment = WkTrainingAssignment.create!(:training_id => @course.id, :user_id => @admin.id, :status => 'assigned',
                                               :assigned_on => Date.current, :due_date => Date.current + 30)
  end

  test 'the training catalogue lists the courses with assignment counts' do
    get '/wktraining/catalog'
    assert_response :success
    assert_includes response.body, 'rhr-topbar'
    assert_includes response.body, 'Security Awareness'
    assert_includes response.body, 'Mandatory'
  end

  test 'the training employees page shows the per employee counts' do
    get '/wktraining/employees'
    assert_response :success
    assert_includes response.body, 'rhr-topbar'
    assert_includes response.body, @admin.name
  end

  test 'the team training page renders' do
    get '/wktraining/team'
    assert_response :success
    assert_includes response.body, 'rhr-topbar'
  end
end
