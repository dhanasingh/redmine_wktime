require_relative '../wktime_test_helper'

# The employee, organization and import screens in the scraped rhr design:
# the department tree, the sortable directory, the import card list and the
# Modern / Legacy switch in both navigation layouts.
class UserOrgImportPagesTest < WktimePagesTestCase
  setup do
    ensure_builtin_groups
    ensure_issue_fixtures
    @admin = sign_in(create_test_user('uoi_admin', true))
    %w[A_EMP A_ATTEND M_BILL A_PAYRL A_TRAIN M_PERF A_RECRUIT].each { |p| grant_erp_permission(@admin, p) }
  end

  test 'departments render as a tree with the children indented under their parent' do
    parent = WkCrmEnumeration.create!(:enum_type => 'DP', :name => 'Northwind Labs', :code => 'NW', :active => true, :position => 1)
    child = WkCrmEnumeration.create!(:enum_type => 'DP', :name => 'Engineering', :code => 'ENG', :active => true, :position => 2,
                                     :department_id => parent.id)
    get '/wkorg/departments'
    assert_response :success
    assert_includes response.body, 'class="rhr-tree"'
    assert_includes response.body, 'padding-inline-start: 16px'
    assert_includes response.body, 'padding-inline-start: 40px'
    assert_includes response.body, 'rhr-tree-name'
    assert_includes response.body, 'New department'
    assert response.body.index('Northwind Labs') < response.body.index('Engineering')
    assert_includes response.body, child.code
  end

  test 'the directory sorts by column and shows the pagination summary' do
    create_test_user('uoi_sort_a', false, 'E-1')
    create_test_user('uoi_sort_b', false, 'E-2')
    get '/wkuser/directory'
    assert_response :success
    assert_includes response.body, 'class="rhr-sort"'
    assert_includes response.body, 'aria-sort'
    assert_includes response.body, 'rhr-pagination'
    assert_includes response.body, 'class="items"'
    assert_includes response.body, 'rhr-required'
    get '/wkuser/directory', :params => { :sort => 'number' }
    assert_response :success
  end

  test 'the import index lists the record types in cards with their template links' do
    get '/wkhrimport'
    assert_response :success
    assert_includes response.body, 'class="rhr-grid"'
    assert_includes response.body, 'rhr-di-organization'
    assert_includes response.body, 'rhr-di-history'
    assert_includes response.body, 'rhr-list'
    assert_includes response.body, '/wkhrimport/departments/template'
    assert_includes response.body, 'Own page'
    assert_includes response.body, 'rhr-empty'
    assert_not_includes response.body, 'class="rhr-table rhr-table"'
  end

  test 'the Modern / Legacy switch is on a paired screen in both navigation layouts' do
    prev = Setting.plugin_redmine_wktime
    %w[left top].each do |layout|
      Setting.plugin_redmine_wktime = (prev || {}).merge('wktime_navigation_layout' => layout)
      get '/wkuser/directory'
      assert_response :success
      assert_select '.rwk-ui-switch', 1, "#{layout} layout carried #{css_select('.rwk-ui-switch').size} switches"
      get '/wkholidayadmin'
      assert_response :success
      assert_select '.rwk-ui-switch', 0
    end
  ensure
    Setting.plugin_redmine_wktime = prev || {}
  end
end
