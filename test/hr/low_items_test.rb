require_relative '../wktime_test_helper'

# The low-severity items: attendance policy grace/auto-close fields on the form
# and the legacy dashboard widgets without inline JS.
class LowItemsTest < WktimePagesTestCase
  setup do
    ensure_builtin_groups
    @admin = sign_in(create_test_user('low_admin', true))
    %w[A_EMP A_ATTEND M_BILL].each { |p| grant_erp_permission(@admin, p) }
  end

  test 'the attendance policy form carries grace minutes and auto-close hours and saves them' do
    get '/wkattendanceadmin/policies/new'
    assert_response :success
    assert_includes response.body, 'policy[grace_minutes]'
    assert_includes response.body, 'policy[auto_close_hours]'

    post '/wkattendanceadmin/policies', :params => { :policy => { :name => 'Standard', :code => 'STD-1',
                                                                  :grace_minutes => '15', :auto_close_hours => '10' } }
    assert_response :redirect
    policy = WkAttendancePolicy.find_by(:code => 'STD-1')
    assert_not_nil policy
    assert_equal 15, policy.grace_minutes
    assert_equal 10, policy.auto_close_hours
  end

  test 'the employee dashboard cards carry data attributes instead of inline handlers' do
    get '/wkdashboard/employee_dashboard'
    assert_response :success
    assert_includes response.body, 'class="emp-box blue"'
    assert_includes response.body, 'data-emp-report='
    assert_not_includes response.body, 'onclick='
  end

  test 'the recruitment and compensation tables have scoped column headers' do
    requisition = WkRecruitmentRequisition.create!(:title => 'QA Engineer', :status => 'open')
    candidate = WkRecruitmentCandidate.create!(:first_name => 'Low', :last_name => 'Item', :email => 'low@example.com')
    WkRecruitmentApplication.create!(:requisition_id => requisition.id, :candidate_id => candidate.id,
                                     :status => 'active', :applied_on => Date.current)
    WkRecruitmentApproval.create!(:requisition_id => requisition.id, :approver_id => @admin.id, :status => 'pending')
    structure = WkCompensationStructure.create!(:code => 'LOW-1', :name => 'Standard structure', :status => 'active')
    WkCompensationRevision.create!(:employee_id => @admin.id, :effective_from => Date.current, :base_amount => 3000,
                                   :structure_id => structure.id, :status => 'applied')
    ['/wkrecruitment/candidates', '/wkrecruitment/approvals',
     "/wkrecruitment/requisitions/#{requisition.id}",
     "/wkcompensation/employees/#{@admin.id}", "/wkcompensation/structures/#{structure.id}/edit"].each do |path|
      get path
      assert_response :success, path
      assert_includes response.body, 'scope="col"', path
    end
  end

  # Redmine adds 2rem of bottom padding to #header only when the module tab strip
  # is shown; ERPmine hides the strip on its pages, so without this rule the band
  # would be 32px shorter there than on the Redmine pages.
  test 'the header band is the same height with and without the module strip' do
    css = File.read(File.expand_path('../../assets/stylesheets/wk-modern.css', __dir__))
    assert_includes css, 'body:not(.has-main-menu) #header { padding-block-end: 2rem; }'

    get '/wkuser/profile'
    assert_response :success
    erp = response.body
    assert_not_includes erp[/<body[^>]*class="([^"]*)"/, 1].to_s, 'has-main-menu'
    get '/projects'
    assert_response :success
    core = response.body
    assert_includes core[/<body[^>]*class="([^"]*)"/, 1].to_s, 'has-main-menu'

    # Same #header content on both sides, so the shared 2rem padding makes the
    # band the same height.
    [[erp, '<h1>Redmine</h1>'], [core, '<h1>Redmine</h1>']].each do |body, heading|
      header = body[%r{<div id="header">.*?<div id="main"}m, 0].to_s
      assert_includes header, heading
      assert_includes header, 'id="quick-search"'
    end
  end

  test 'the invoice summary cards carry data attributes instead of inline handlers' do
    previous = Setting.plugin_redmine_wktime
    Setting.plugin_redmine_wktime = (previous || {}).merge('wktime_enable_billing_module' => '1',
                                                           'wktime_enable_dashboards_module' => '1')
    begin
      get '/wkdashboard'
      assert_response :success
      assert_includes response.body, 'data-inv-report'
      assert_not_includes response.body, 'onclick='
    ensure
      Setting.plugin_redmine_wktime = previous || {}
    end
  end
end
