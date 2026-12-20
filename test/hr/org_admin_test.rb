require_relative '../wktime_test_helper'

# Step 8: the department / job grade / position / cost centre screens, and
# step 7: the scrap's separate new / edit URLs.
class WkOrgAdminTest < WktimePagesTestCase
  setup do
    ensure_builtin_groups
    @admin = sign_in(create_test_user('org_admin', true))
  end

  test 'each organisation master screen lists and creates its entries' do
    WkCrmEnumeration.create!(:name => 'Engineering', :enum_type => 'DP', :position => '1', :active => true)
    get '/wkorg/departments'
    assert_response :success
    assert_includes response.body, 'Departments'
    assert_includes response.body, 'Engineering'
    get '/wkorg/departments/new'
    assert_response :success
    assert_includes response.body, 'entry[name]'
    post '/wkorg/departments', :params => { :entry => { :name => 'Finance', :position => '2', :active => '1' } }
    assert_response :redirect
    assert WkCrmEnumeration.where(:enum_type => 'DP', :name => 'Finance').exists?
    entry = WkCrmEnumeration.where(:enum_type => 'DP', :name => 'Finance').first
    get "/wkorg/departments/#{entry.id}/edit"
    assert_response :success
    assert_includes response.body, 'Finance'
    post "/wkorg/departments/#{entry.id}/delete"
    assert_response :redirect
    assert_not WkCrmEnumeration.where(:id => entry.id).exists?
    %w[/wkorg/job_grades /wkorg/positions /wkorg/cost_centers].each do |path|
      get path
      assert_response :success, path
    end
  end

  test 'a user without the HR admin permission cannot open the organisation screens' do
    sign_in(create_test_user('org_plain', false))
    get '/wkorg/departments'
    assert_response :forbidden
  end

  # The scrap's own new / edit URLs. A new form needs no record, so it must
  # answer 200; an edit form needs a record, so a missing id is refused with
  # 403/404 — the point guarded here is that the route itself exists.
  EDIT_PATHS = %w[
    /wkpublicholiday/calendars/1/edit /wkpublicholiday/categories/1/edit
    /wkattendanceadmin/policies/1/edit /wkleaveadmin/calendars/1 /wkexpenseadmin/policies/1/edit
    /wkpayrolladmin/groups/1/edit /wkpayrolladmin/periods/1 /wkpayrolladmin/runs/1
    /wkperformance/cycles/1/edit /wkperformance/plans/1/edit /wktraining/catalog/1/edit
    /wktraining/catalog/1/sessions/new
    /wktraining/sessions/1/edit /wktraining/employees/1 /wkonboarding/templates/1/edit
    /wkhrdocument/categories/1/edit /wkworkforce/allocations/1 /wkworkforce/workload/1
  ].freeze

  test 'the scrap new and edit URLs open the page that holds the form' do
    %w[/wkpublicholiday/calendars/new /wkpublicholiday/categories/new
       /wkattendanceadmin/policies/new /wkmyattendance/corrections/new
       /wkexpenseadmin/categories/new /wkexpenseadmin/advances/new
       /wkpayrolladmin/groups/new /wkpayrolladmin/payslip_countries/new
       /wkpayrolladmin/payslip_templates/new /wkperformance/cycles/new
       /wkperformance/plans/new /wktraining/admin /wktraining/requirements/new
       /wktraining/catalog/new
       /wktraining/completions/new /wkonboarding/templates/new
       /wkonboarding/checklists/new /wkhrdocument/categories/new
       /wkorg/departments/new /wkorg/positions/new /wkorg/job_grades/new
       /wkorg/cost_centers/new /wkorg/locations/new /wkaccess/roles/new
       /wkaccess/webhooks/new].each do |path|
      get path
      assert_response :success, "#{path} answered #{response.status}"
    end
    EDIT_PATHS.each do |path|
      begin
        Rails.application.routes.recognize_path(path, :method => :get)
      rescue StandardError => e
        flunk "no route for #{path}: #{e.message}"
      end
      get path
      assert_includes [200, 403, 404], response.status, "#{path} answered #{response.status}"
    end
    employee = create_test_user('org_emp', false)
    get "/wkuser/#{employee.id}/termination/new"
    assert_response :success
  end
end
