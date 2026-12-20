require_relative '../wktime_test_helper'

# Render check for the pages whose handlers were moved from inline on*
# attributes to data-wk-action: every one of them still renders, and the
# response carries no inline handler of the plugin's own.
class DelegatedActionsTest < WktimePagesTestCase
  PATHS = %w[
    /wkdelivery /wkdelivery/edit /wkshipment /wkshipment/new /wkshipment/edit
    /wkproduct /wkproduct/edit /wkproductitem /wkproductitem/edit
    /wkexchangerate /wkgltransaction /wkgltransaction/edit /wkpayment /wkpayment/edit
    /wklocation /wklocation/edit
    /wksurvey /wklead /wkopportunity /wkrfq /wkasset
    /wkattendance /wkattendance/leavesettings /wktime
    /wkpayroll/user_salary_settings /wkskill /wkreport
  ].freeze

  # Redmine core renders this one from app/views/attachments/_form.html.erb.
  CORE_HANDLER = 'addInputFiles'.freeze

  setup do
    ensure_builtin_groups
    ensure_issue_fixtures
    @admin = sign_in(create_test_user('delegated_actions_admin', true))
    %w[A_EMP A_ATTEND V_REPORT A_PAYRL ADM_ERP A_PLANNER A_SKILL M_BILL].each { |p| grant_erp_permission(@admin, p) }
    @previous_settings = Setting.plugin_redmine_wktime || {}
    Setting.plugin_redmine_wktime = @previous_settings.merge(@previous_settings.keys.grep(/enable/).map { |k| [k, '1'] }.to_h)
                                            .merge('wktime_enable_skills_module' => '1')
    @location = WkLocation.create!(:name => 'Render check location', :location_type_id => create_enum('LT', 'Office').id)
    category = WkProductCategory.find_or_create_by!(:name => 'Render check category')
    uom = WkMesureUnit.first || WkMesureUnit.create!(:short_desc => 'Nos')
    attribute_group = WkAttributeGroup.first || WkAttributeGroup.create!(:name => 'Render check group')
    WkProduct.new(:name => 'Render check product', :product_type => 'I', :category => category,
                  :uom => uom, :attribute_group => attribute_group).save(validate: false)
  end

  teardown do
    Setting.plugin_redmine_wktime = @previous_settings
  end

  def pages
    PATHS + ["/wkattendance/clockedit?date=#{Date.current}&user_id=#{@admin.id}",
             "/wkproductitem/assemble_item?location_id=#{@location.id}"]
  end

  test 'converted pages render and carry no inline handler' do
    failures = []
    inline = []
    pages.each do |path|
      get path
      failures << [path, response.status] unless response.status == 200
      response.body.to_s.scan(/\bon(?:click|change|input|keyup)\s*=\s*["']([^"']*)["']/) do |match|
        inline << [path, match[0]] unless match[0].include?(CORE_HANDLER)
      end
    end
    assert_equal [], failures, "pages that no longer render:\n#{failures.inspect}"
    assert_equal [], inline, "inline handlers in the rendered pages:\n#{inline.uniq.inspect}"
  end
end
