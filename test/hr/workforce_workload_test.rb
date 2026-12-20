require_relative '../wktime_test_helper'

class WorkforceWorkloadPagesTest < WktimePagesTestCase
  setup do
    ensure_builtin_groups
    @admin = sign_in(create_test_user('wf_admin', true))
    grant_erp_permission(@admin, 'A_EMP')
    project = Project.new(:name => 'WF Workload Project', :identifier => 'wf-workload-project', :is_public => true)
    save_ignoring_fts(project)
    @allocation = WkWorkforceAllocation.create!(:project_id => project.id, :employee_id => @admin.id,
                                                :start_on => Date.current - 5, :end_on => Date.current + 5,
                                                :allocation_percent => 60, :allocation_mode => 'percent', :status => 'planned')
  end

  test 'the workload page lists the project workload and its planned hours' do
    get '/wkworkforce/workload', :params => { :from => (Date.current - 1).to_s, :to => (Date.current + 1).to_s }
    assert_response :success
    assert_includes response.body, 'rhr-topbar'
    assert_includes response.body, 'Project workload'
    assert_includes response.body, 'Planned (h)'
    assert_includes response.body, 'WF Workload Project'
  end
end
