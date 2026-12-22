require_relative '../wktime_test_helper'

# The rebuilt forms carry the scrap's fieldset/grid design in both navigation
# layouts (left nav sidebar shell and top nav tab strip).
class LayoutFieldsetsTest < WktimePagesTestCase
  setup do
    ensure_builtin_groups
    ensure_issue_fixtures
    @admin = sign_in(create_test_user('layout_fields_admin', true))
    %w[A_EMP A_ATTEND A_PAYRL A_BILL M_BILL].each { |p| grant_erp_permission(@admin, p) }
    @group = WkPayrollGroup.create!(:name => 'Layout group', :active => true)
    @country = WkPayslipCountry.create!(:country => 'Layout land', :code => 'LL', :active => true)
    @template = WkPayslipTemplate.create!(:name => 'Layout template', :active => true)
    @onb = WkOnboardingTemplate.create!(:name => 'Layout onboarding', :active => true, :tasks => 'Task A|task||||1|')
    @training = WkTraining.create!(:name => 'Layout course', :active => true)
    @session = WkTrainingSession.create!(:training_id => @training.id, :starts_at => Time.current, :status => 'scheduled')
    @leave = WkLeaveReq.new
  end

  def with_plugin_settings(values)
    previous = Setting.plugin_redmine_wktime
    Setting.plugin_redmine_wktime = (previous || {}).merge(values)
    yield
  ensure
    Setting.plugin_redmine_wktime = previous || {}
  end

  PAGES = {
    '/wkpayrolladmin/countries/%{country}/edit' => 3,
    '/wkpayrolladmin/groups/%{group}/edit' => 3,
    '/wkpayrolladmin/templates/%{template}' => 3,
    '/wkpayrolladmin/templates/new' => 0,
    '/wkonboarding/templates/%{onb}/edit' => 3,
    '/wktraining/sessions/%{session}/edit' => 1,
    '/wkleaverequest/new' => 1,
    '/wkaccess' => 0
  }.freeze

  %w[left top].each do |layout|
    test "the form pages keep the scrap fieldset/grid design in the #{layout} layout" do
      with_plugin_settings('wktime_navigation_layout' => layout) do
        PAGES.each do |path, fieldsets|
          url = path % { :country => @country.id, :group => @group.id, :template => @template.id,
                         :onb => @onb.id, :session => @session.id }
          get url
          assert_response :success, "#{layout} #{url}"
          if fieldsets.positive?
            assert_equal fieldsets, response.body.scan('class="rhr-fieldset"').size, "#{layout} #{url} fieldsets"
          end
          assert_includes response.body, 'class="rhr-fields"', "#{layout} #{url} grid" if fieldsets.positive? || path.include?('access') || path.include?('templates/new')
        end
        get "/wkpayrolladmin/countries/#{@country.id}/edit"
        assert_includes response.body, 'class="rps-inline"'
        assert_not_includes response.body, 'rhr-check-group'
      end
    end
  end
end
