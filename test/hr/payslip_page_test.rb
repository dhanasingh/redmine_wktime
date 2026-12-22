require_relative '../wktime_test_helper'

# The payslip detail page as the scrap has it: facts card with the status pill and
# the SHA-256 of the issued file, a revision timeline, and the Reissue / Withdraw
# blocks inside collapsible details elements whose reason is required.
class PayslipPageTest < WktimePagesTestCase
  setup do
    ensure_builtin_groups
    @admin = create_test_user('ps_page_admin', true)
    @employee = create_test_user('ps_page_emp')
    grant_erp_permission(@admin, 'A_EMP')
    @entity = WkPayslipEntity.create!(:name => 'Page Demo GmbH', :code => 'RKPAGE',
                                      :reference_pattern => WkPayslipEntity::DEFAULT_REFERENCE_PATTERN, :status => 'active')
    @payslip = WkPayslip.create!(:user_id => @employee.id, :period_name => '2026-10', :gross => 1000, :deductions => 100,
                                 :net => 900, :status => 'issued', :issued_on => Date.new(2026, 10, 31))
    WkPayslipLine.create!(:payslip_id => @payslip.id, :code => 'BASIC', :name => 'Basic', :kind => 'earning',
                          :basis => 'manual', :amount => 1000, :source => 'manual')
    @payslip.assign_reference!
    @payslip.update(:sha256 => @payslip.content_digest)
  end

  test 'the payslip page uses the scrap markup' do
    sign_in(@admin)
    get "/wkpayrolladmin/payslips/#{@payslip.id}"
    assert_response :success
    body = response.body
    assert_includes body, 'rps-facts'
    assert_includes body, 'rps-timeline'
    assert_includes body, 'rps-hash'
    assert_includes body, '<details class="rps-action">'
    assert_includes body, 'class="rhr-required"'
    assert_includes body, 'rhr-btn--danger'
    assert_includes body, @payslip.reference
    assert_includes body, @payslip.sha256
    assert_not_includes body, '<table'
  end

  test 'a payslip saved through the form gets a reference and a SHA-256' do
    sign_in(@admin)
    post '/wkpayrolladmin/payslips', :params => { :payslip => { :user_id => @employee.id, :period_name => '2026-11',
                                                               :gross => 500, :deductions => 50, :status => 'issued',
                                                               :issued_on => '2026-11-30' } }
    assert_response :redirect
    created = WkPayslip.where(:period_name => '2026-11').order(:id).last
    assert created.reference.start_with?('RKPAGE-202611-')
    assert_equal 64, created.sha256.to_s.length
  end

  test 'reissue and withdraw need a reason' do
    sign_in(@admin)
    post "/wkpayrolladmin/payslips/#{@payslip.id}/reissue", :params => { :reason => '' }
    assert_response :redirect
    assert_equal 1, @payslip.revisions.size
    post "/wkpayrolladmin/payslips/#{@payslip.id}/reissue", :params => { :reason => 'Correction' }
    assert_response :redirect
    new_id = response.location.to_s.split('/').last.to_i
    assert_equal 2, @payslip.revisions.size
    post "/wkpayrolladmin/payslips/#{new_id}/withdraw", :params => { :reason => '' }
    assert_equal 'issued', WkPayslip.find(new_id).status
    post "/wkpayrolladmin/payslips/#{new_id}/withdraw", :params => { :reason => 'Wrong period' }
    assert_equal 'withdrawn', WkPayslip.find(new_id).status
  end
end
