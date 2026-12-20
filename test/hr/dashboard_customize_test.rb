require_relative '../wktime_test_helper'

# The role dashboards carry the scraped Customize button: a user drags the
# cards into their own layout, and an HR administrator sets the dashboard each
# access role opens first and the default layout of its cards.
class DashboardCustomizeTest < WktimePagesTestCase
  setup do
    ensure_builtin_groups
    @admin = sign_in(create_test_user('dash_admin', true))
  end

  # A card carries the scrap contract: id, data-widget, the saved order as
  # --od, the width as --d, its own data-src and the refresh interval.
  def assert_card(body, key, order, width)
    start = body.index(%(id="rhr-card-#{key}"))
    assert_not_nil start, "#{key} is missing its card id"
    seg = body[start...(body.index('</section>', start) || body.length)]
    assert_includes seg, %(data-widget="#{key}")
    assert_includes seg, %(data-size="#{width}")
    assert_includes seg, %(--od:#{order};)
    assert_includes seg, %(--om:#{order})
    assert_includes seg, %(data-src="/wkdashboard/widgets/)
    assert_includes seg, 'data-refresh="300"'
    assert_includes seg, %(aria-labelledby="rhr-cardh-#{key}")
  end

  def layout_of(*keys)
    { :desktop => keys.each_with_index.map { |key, index| { :w => key, :s => 12 } },
      :tablet => keys.each_with_index.map { |key, index| { :w => key, :s => 6 } } }.to_json
  end

  test 'a Redmine administrator reaches the HR admin dashboard without an ERP group grant' do
    get '/wkdashboard/hr_admin'
    assert_response :success
    assert_includes response.body, 'Total employees'
    assert_includes response.body, 'id="rhr-i-edit"'
  end

  test 'a user without the HR admin permission is refused' do
    sign_in(create_test_user('dash_plain', false))
    get '/wkdashboard/hr_admin'
    assert_response :forbidden
  end

  test 'the dashboard renders the Customize button and the layout hooks' do
    get '/wkdashboard/hr_admin'
    assert_response :success
    assert_includes response.body, 'Customize'
    assert_includes response.body, 'data-rhr-dashboard="hr_admin"'
    assert_includes response.body, 'data-layout-url="/wkdashboard/layout?dashboard=hr_admin"'
    assert_includes response.body, 'data-edit="0"'
    assert_includes response.body, 'data-widget="workforce_total"'
    assert_includes response.body, 'data-widget="workforce_exits"'
  end

  test 'edit mode turns the dashboard into a draggable layout' do
    get '/wkdashboard/hr_admin', :params => { :edit => '1' }
    assert_response :success
    assert_includes response.body, 'data-edit="1"'
    assert_includes response.body, 'Reset layout'
    assert_includes response.body, 'Done'
  end

  test 'saving a layout reorders the cards for that user only' do
    other = create_test_user('dash_other', false)
    post '/wkdashboard/layout', :params => { :dashboard => 'hr_admin', :layout => layout_of('workforce_exits', 'workforce_total') },
                                :xhr => true, :headers => { 'Accept' => 'application/json' }
    assert_response :success
    assert_includes response.body, 'Layout saved'

    get '/wkdashboard/hr_admin'
    assert_response :success
    assert_card(response.body, 'workforce_exits', 0, 12)
    assert_card(response.body, 'workforce_total', 1, 12)

    sign_in(other)
    grant_erp_permission(other, 'A_EMP')
    get '/wkdashboard/hr_admin'
    assert_response :success
    assert_card(response.body, 'workforce_total', 0, 6)
  end

  test 'the layout only keeps the cards of that dashboard with widths in the grid' do
    layout = { :desktop => [{ :w => 'workforce_exits', :s => 99 }, { :w => 'not_a_card', :s => 12 }],
               :tablet => [] }.to_json
    post '/wkdashboard/layout', :params => { :dashboard => 'hr_admin', :layout => layout },
                                :xhr => true, :headers => { 'Accept' => 'application/json' }
    assert_response :success
    saved = JSON.parse(WkDashboardLayout.where(:user_id => @admin.id, :dashboard => 'hr_admin').first.layout)
    assert_equal [{ 'w' => 'workforce_exits', 's' => 6 }], saved['desktop']
  end

  test 'an unknown dashboard or a broken layout is rejected' do
    post '/wkdashboard/layout', :params => { :dashboard => 'nowhere', :layout => '{}' }
    assert_response :forbidden
    post '/wkdashboard/layout', :params => { :dashboard => 'hr_admin', :layout => 'not json' },
                                :xhr => true, :headers => { 'Accept' => 'application/json' }
    assert_response :unprocessable_entity
    assert_nil WkDashboardLayout.where(:user_id => @admin.id, :dashboard => 'hr_admin').first
  end

  test 'edit mode offers a widget library that removes and adds cards' do
    get '/wkdashboard/hr_admin', :params => { :edit => '1' }
    assert_response :success
    assert_includes response.body, 'Remove card'
    assert_includes response.body, 'Every card of this dashboard is shown.'
    post '/wkdashboard/layout/toggle', :params => { :dashboard => 'hr_admin', :widget => 'workforce_total', :add => '0' }
    assert_response :redirect
    get '/wkdashboard/hr_admin'
    assert_response :success
    assert_not_includes response.body, 'id="rhr-card-workforce_total"'
    assert_includes response.body, 'id="rhr-card-workforce_exits"'
    get '/wkdashboard/hr_admin', :params => { :edit => '1' }
    assert_includes response.body, 'Add a card'
    assert_includes response.body, 'Total employees'
    post '/wkdashboard/layout/toggle', :params => { :dashboard => 'hr_admin', :widget => 'workforce_total', :add => '1' }
    get '/wkdashboard/hr_admin'
    assert_includes response.body, 'id="rhr-card-workforce_total"'
    assert WkDashboardLayout.visible_keys('hr_admin', WkDashboardLayout.where(:user_id => @admin.id, :dashboard => 'hr_admin').first.layout).include?('workforce_total')
  end

  test 'an unknown card cannot be toggled' do
    post '/wkdashboard/layout/toggle', :params => { :dashboard => 'hr_admin', :widget => 'nope', :add => '1' }
    assert_response :forbidden
  end

  test 'resetting the layout puts the cards back in the page order' do
    post '/wkdashboard/layout', :params => { :dashboard => 'hr_admin', :layout => layout_of('workforce_exits', 'workforce_total') }
    assert_equal 1, WkDashboardLayout.where(:user_id => @admin.id, :dashboard => 'hr_admin').count
    post '/wkdashboard/layout/reset', :params => { :dashboard => 'hr_admin' }
    assert_response :redirect
    assert_equal 0, WkDashboardLayout.where(:user_id => @admin.id, :dashboard => 'hr_admin').count
    get '/wkdashboard/hr_admin'
    assert_card(response.body, 'workforce_total', 0, 6)
  end

  test 'the dashboards admin page lists the access roles with their opens first choice' do
    role = WkHrRole.create!(:name => 'Compensation Manager', :permissions => '')
    get '/wkdashboard/admin'
    assert_response :success
    assert_includes response.body, 'Default dashboards of access roles'
    assert_includes response.body, 'Compensation Manager'
    assert_includes response.body, "defaults[#{role.id}]"
    assert_includes response.body, "edit=1&amp;role=#{role.id}"
  end

  test 'an HR administrator without the Redmine administrator flag cannot open the dashboards admin page' do
    hr_user = sign_in(create_test_user('dash_hradmin', false))
    grant_erp_permission(hr_user, 'A_EMP')
    get '/wkdashboard/admin'
    assert_response :forbidden
  end

  test 'saving opens first makes Home open that dashboard for the role member' do
    role = WkHrRole.create!(:name => 'Finance Administrator', :permissions => '')
    post '/wkdashboard/admin', :params => { :defaults => { role.id => 'finance' } }
    assert_redirected_to '/wkdashboard/admin'
    assert_equal 'finance', role.reload.default_dashboard

    member = create_test_user('dash_member', false)
    grant_erp_permission(member, 'A_EMP')
    WkHrRoleAssignment.create!(:role_id => role.id, :user_id => member.id, :scope => 'all')
    sign_in(member)
    get '/wkdashboard/home'
    assert_response :success
    assert_includes response.body, 'Total payroll cost'
    assert_includes response.body, 'Customize'
  end

  test 'Home opens the HR admin dashboard with Customize for an administrator' do
    get '/wkdashboard/home'
    assert_response :success
    assert_includes response.body, 'data-rhr-dashboard="hr_admin"'
    assert_includes response.body, 'Customize'
    assert_includes response.body, 'rhr-dash-switcher'
  end

  test 'Home opens My dashboard for a user without the HR admin permission' do
    user = sign_in(create_test_user('dash_home_plain', false))
    assert_not WkHrRoleAssignment.where(:user_id => user.id).exists?
    get '/wkdashboard/home'
    assert_response :success
    assert_includes response.body, 'data-rhr-dashboard="employee"'
    assert_includes response.body, 'Customize'
  end

  test 'a role default layout is applied to the members without their own layout' do
    role = WkHrRole.create!(:name => 'HR Manager', :permissions => '')
    post '/wkdashboard/layout', :params => { :dashboard => 'hr_admin', :role_id => role.id,
                                             :layout => layout_of('workforce_exits', 'workforce_total') }
    assert_response :redirect

    member = create_test_user('dash_role_member', false)
    grant_erp_permission(member, 'A_EMP')
    WkHrRoleAssignment.create!(:role_id => role.id, :user_id => member.id, :scope => 'all')
    sign_in(member)
    get '/wkdashboard/hr_admin'
    assert_response :success
    assert_card(response.body, 'workforce_exits', 0, 12)
  end

  test 'editing a role layout needs the dashboards admin right' do
    role = WkHrRole.create!(:name => 'Auditor', :permissions => '')
    user = sign_in(create_test_user('dash_editor', false))
    grant_erp_permission(user, 'A_EMP')
    post '/wkdashboard/layout', :params => { :dashboard => 'hr_admin', :role_id => role.id,
                                             :layout => layout_of('workforce_exits', 'workforce_total') }
    assert_response :forbidden
    get '/wkdashboard/hr_admin', :params => { :role => role.id }
    assert_response :forbidden
  end
end
