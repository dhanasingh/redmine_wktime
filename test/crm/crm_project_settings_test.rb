require_relative 'crm_test_helper'

class CrmProjectSettingModelTest < CrmTestCase
  setup do
    @project = Project.new(:name => 'Crm Setting Project', :identifier => 'crm-setting-project', :is_public => true)
    save_ignoring_fts(@project)
  end

  test 'every feature is on when a project has no row' do
    WkCrmProjectSetting::FEATURES.each_key do |feature|
      assert WkCrmProjectSetting.enabled?(@project.id, feature)
    end
    assert WkCrmProjectSetting.enabled?(nil, 'tags')
  end

  test 'a feature is off once it is set to zero' do
    WkCrmProjectSetting.set(@project.id, 'tags', false)
    assert_not WkCrmProjectSetting.enabled?(@project.id, 'tags')
    assert WkCrmProjectSetting.enabled?(@project.id, 'import')
    WkCrmProjectSetting.set(@project.id, 'tags', true)
    assert WkCrmProjectSetting.enabled?(@project.id, 'tags')
  end

  test 'setting the same feature twice keeps one row' do
    WkCrmProjectSetting.set(@project.id, 'import', false)
    WkCrmProjectSetting.set(@project.id, 'import', true)
    assert_equal 1, WkCrmProjectSetting.where(:project_id => @project.id, :name => 'import').count
  end

  test 'for_project fills the missing features with the defaults' do
    WkCrmProjectSetting.set(@project.id, 'duplicates', false)
    settings = WkCrmProjectSetting.for_project(@project.id)
    assert_equal false, settings['duplicates']
    assert_equal true, settings['tags']
    assert_equal true, WkCrmProjectSetting.for_project(nil)['duplicates']
  end
end

class CrmProjectSettingPagesTest < WktimePagesTestCase
  setup do
    ensure_builtin_groups
    @project = Project.new(:name => 'Crm Page Project', :identifier => 'crm-page-project', :is_public => true)
    save_ignoring_fts(@project)
    @admin = sign_in(create_test_user('crm_ps_admin'))
    grant_erp_permission(@admin, 'A_CRM_PRVLG', 'CRM')
  end

  test 'a CRM admin sees the settings page with the projects' do
    get '/wkcrmprojectsettings'
    assert_response :success
    assert_includes response.body, 'Crm Page Project'
    assert_includes response.body, 'wk_crm_ps_'
  end

  test 'saving turns a feature off for the project' do
    post '/wkcrmprojectsettings', :params => { :settings => { @project.id.to_s => { :_present => '1', :tags => '1' } } }
    assert_response :redirect
    assert WkCrmProjectSetting.enabled?(@project.id, 'tags')
    assert_not WkCrmProjectSetting.enabled?(@project.id, 'reminders')
  end

  test 'a project with no boxes ticked is saved as all off' do
    WkCrmProjectSetting.set(@project.id, 'tags', true)
    post '/wkcrmprojectsettings', :params => { :settings => { @project.id.to_s => { :_present => '1' } } }
    WkCrmProjectSetting::FEATURES.each_key do |feature|
      assert_not WkCrmProjectSetting.enabled?(@project.id, feature)
    end
  end

  test 'a user without the CRM admin permission is refused' do
    sign_in(create_test_user('crm_ps_reader'))
    grant_erp_permission(User.current, 'B_CRM_PRVLG', 'CRM')
    get '/wkcrmprojectsettings'
    assert_response :forbidden
    post '/wkcrmprojectsettings', :params => { :settings => { @project.id.to_s => { :_present => '1' } } }
    assert_response :forbidden
  end

  test 'a project feature that is off removes its CRM tab' do
    previous = Setting.plugin_redmine_wktime
    Setting.plugin_redmine_wktime = (previous || {}).merge('wktime_navigation_layout' => 'top')
    get '/wklead', :params => { :project_id => @project.id }
    assert_response :success
    assert_includes response.body, 'tab-wkcrmreminders'
    WkCrmProjectSetting.set(@project.id, 'reminders', false)
    get '/wklead', :params => { :project_id => @project.id }
    assert_response :success
    assert_not_includes response.body, 'tab-wkcrmreminders'
    assert_includes response.body, 'tab-wkcrmimport'
  ensure
    Setting.plugin_redmine_wktime = previous || {}
  end
end
