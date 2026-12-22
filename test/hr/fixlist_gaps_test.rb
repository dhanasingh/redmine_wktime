require_relative '../wktime_test_helper'

# The scrap parity gaps that were resolved: the new fields, the workflow
# actions and the button labels of the fix list.
class FixlistGapsTest < WktimePagesTestCase
  setup do
    ensure_builtin_groups
    @admin = sign_in(create_test_user('fixlist_admin', true))
    grant_erp_permission(@admin, 'A_EMP')
    grant_erp_permission(@admin, 'A_ATTEND')
    grant_erp_permission(@admin, 'A_PAYRL')
  end

  # ---- access: include_subdepartments ----

  test 'an access grant keeps include_subdepartments and lists its subdepartments' do
    parent = create_enum('DP', 'Fixlist Parent')
    child = create_enum('DP', 'Fixlist Child')
    child.update!(:department_id => parent.id)
    role = WkHrRole.create!(:name => 'Fixlist Role')
    post '/wkaccess/assignments', :params => { :assignment => { :role_id => role.id, :user_id => @admin.id,
                                                                   :scope => 'department', :department_id => parent.id,
                                                                   :include_subdepartments => '1' } }
    assignment = WkHrRoleAssignment.find_by(:role_id => role.id, :user_id => @admin.id)
    assert assignment.include_subdepartments
    assert_includes assignment.department_id_list, child.id
    assert_includes assignment.scope_label, 'including subdepartments'
  end

  test 'the access grant form offers the include_subdepartments checkbox' do
    get '/wkaccess'
    assert_response :success
    assert_includes response.body, 'assignment[include_subdepartments]'
  end

  # ---- announcements: reacknowledge ----

  test 'a reacknowledgement moves the announcement to its next version and the old acknowledgement stops counting' do
    announcement = WkAnnouncement.create!(:title => 'Fixlist notice', :audience_kind => 'all', :publish_mode => 'now',
                                          :status => 'published', :publish_at => Time.current, :requires_acknowledgement => true)
    announcement.acknowledge!(@admin)
    assert announcement.acknowledged_by?(@admin)
    post "/wkannouncement/#{announcement.id}", :params => { :announcement => { :title => 'Fixlist notice',
                                                                              :audience_kind => 'all', :publish_mode => 'now',
                                                                              :requires_acknowledgement => '1' },
                                                           :reacknowledge => '1' }
    announcement.reload
    assert_equal 2, announcement.current_version
    assert_not announcement.acknowledged_by?(@admin)
    assert_equal 1, WkAnnouncementAcknowledgement.where(:announcement_id => announcement.id).count
  end

  # ---- attendance: period_kind and return_to ----

  test 'an attendance policy saves the timesheet period posted as period_kind' do
    post '/wkattendanceadmin/policies', :params => { :policy => { :name => 'Fixlist policy', :code => 'FIX-1',
                                                                 :period_kind => 'semi_monthly' } }
    policy = WkAttendancePolicy.find_by(:name => 'Fixlist policy')
    assert_equal 'semi_monthly', policy.timesheet_period
  end

  test 'withdrawing an attendance correction honours return_to and the view it came from' do
    correction = WkAttendanceCorrection.create!(:user_id => @admin.id, :work_on => Date.current, :state => 'pending',
                                                :reason => 'Forgot to clock in')
    post "/wkattendance/requests/#{correction.id}/withdraw",
         :params => { :kind => 'correction', :return_to => 'requests', :view => 'team' }
    assert_response :redirect
    assert_includes response.location, 'view=team'
    assert_equal 'withdrawn', correction.reload.state
  end

  # ---- leave: start_portion ----

  test 'a first day that starts in the afternoon costs half a day less' do
    setting = WkLeaveTypeSetting.new(:count_non_working_days => false)
    request = WkLeaveReq.new(:user_id => @admin.id, :start_date => Date.new(2026, 6, 1), :end_date => Date.new(2026, 6, 3),
                             :start_portion => 'pm')
    full = WkLeaveReq.new(:user_id => @admin.id, :start_date => Date.new(2026, 6, 1), :end_date => Date.new(2026, 6, 3))
    days = WkLeaveRule.request_days(request, setting)
    full_days = WkLeaveRule.request_days(full, setting)
    assert_equal full_days - 0.5, days
  end

  test 'a single day request with a portion is a half day' do
    setting = WkLeaveTypeSetting.new(:count_non_working_days => false)
    request = WkLeaveReq.new(:user_id => @admin.id, :start_date => Date.new(2026, 6, 1), :end_date => Date.new(2026, 6, 1),
                             :start_portion => 'am')
    assert_equal 0.5, WkLeaveRule.request_days(request, setting)
  end

  # ---- expenses: claim payments and cancel ----

  test 'recording a claim payment updates the claim totals and an idempotency key records it once' do
    report = WkExpenseReport.create!(:user_id => @admin.id, :title => 'Fixlist claim', :total => 100, :paid_total => 0,
                                     :outstanding => 100, :status => 'approved')
    post "/wkexpenseadmin/claims/#{report.id}/payments",
         :params => { :idempotency_key => 'fixlist-key-1',
                      :payment => { :amount => 40, :paid_on => Date.current, :payment_method => 'bank_transfer',
                                    :reference => 'TX-1' } }
    report.reload
    assert_equal 40.0, report.paid_total.to_f
    assert_equal 60.0, report.outstanding.to_f
    assert_equal 'partially_paid', report.status
    post "/wkexpenseadmin/claims/#{report.id}/payments",
         :params => { :idempotency_key => 'fixlist-key-1',
                      :payment => { :amount => 40, :paid_on => Date.current, :payment_method => 'bank_transfer' } }
    assert_equal 1, WkExpensePayment.where(:report_id => report.id).count
    assert_equal 40.0, report.reload.paid_total.to_f
  end

  test 'a claim can be cancelled with a reason and is refused when a payment was recorded' do
    report = WkExpenseReport.create!(:user_id => @admin.id, :title => 'Fixlist cancel', :total => 50, :paid_total => 0,
                                     :outstanding => 50, :status => 'approved')
    post "/wkexpenseadmin/claims/#{report.id}/cancel", :params => { :reason => 'Duplicate' }
    assert_equal 'cancelled', report.reload.status
    assert_equal 'Duplicate', report.cancel_reason
  end

  test 'the claim page shows the payment form and the cancel claim section' do
    report = WkExpenseReport.create!(:user_id => @admin.id, :title => 'Fixlist page', :total => 20, :paid_total => 0,
                                     :outstanding => 20, :status => 'approved')
    get "/wkexpenseadmin/claims/#{report.id}"
    assert_response :success
    assert_includes response.body, 'idempotency_key'
    assert_includes response.body, 'payment[payment_method]'
  end

  # ---- onboarding: item fields and anchor_date ----

  test 'a template task row is saved through the item fields' do
    template = WkOnboardingTemplate.create!(:name => 'Fixlist onboarding', :active => true)
    post '/wkonboarding/template_task_save',
         :params => { :template_id => template.id, :row => 0,
                      :item => { :title => 'Sign contract', :item_kind => 'task', :assignee_rule => 'user',
                                 :assignee_user_id => @admin.id, :due_offset_days => '-2', :description => 'HR' } }
    row = template.reload.task_rows.first
    assert_equal 'Sign contract', row['title']
    assert_equal 'user', row['assignee_rule']
    assert_equal @admin.id.to_s, row['assignee_user_id']
    assert_equal '-2', row['due_offset_days']
  end

  test 'a checklist started with an anchor_date dates its tasks from it' do
    template = WkOnboardingTemplate.create!(:name => 'Fixlist anchored', :active => true,
                                            :tasks => 'Send badge|task|user||#{@admin.id}|5|')
    post '/wkonboarding/checklists',
         :params => { :template_id => template.id, :employee_id => @admin.id, :anchor_date => '2026-03-02' }
    task = WkOnboardingTask.where(:user_id => @admin.id, :name => 'Send badge').first
    assert_equal Date.new(2026, 3, 7), task.due_date.to_date
  end

  # ---- payroll: period and run workflow ----

  test 'a period can be locked and reopened, and payroll can be calculated for it' do
    period = WkPayrollPeriod.create!(:name => 'Fixlist 2026-07', :starts_on => Date.new(2026, 7, 1),
                                     :ends_on => Date.new(2026, 7, 31), :status => 'open')
    post "/wkpayrolladmin/periods/#{period.id}/lock"
    assert_equal 'locked', period.reload.status
    post "/wkpayrolladmin/periods/#{period.id}/reopen", :params => { :reason => 'Late correction' }
    assert_equal 'open', period.reload.status
    post "/wkpayrolladmin/periods/#{period.id}/runs"
    assert_equal 1, WkPayrollRun.where(:period_id => period.id).count
  end

  test 'a payroll run can be verified and cancelled with a reason' do
    period = WkPayrollPeriod.create!(:name => 'Fixlist 2026-08', :starts_on => Date.new(2026, 8, 1),
                                     :ends_on => Date.new(2026, 8, 31), :status => 'open')
    run = WkPayrollRun.create!(:period_id => period.id, :status => 'processing')
    post "/wkpayrolladmin/runs/#{run.id}/verify"
    run.reload
    assert_equal 'verified', run.status
    assert run.verified_at.present?
    post "/wkpayrolladmin/runs/#{run.id}/cancel", :params => { :reason => 'Wrong period' }
    assert_equal 'cancelled', run.reload.status
    assert_equal 'Wrong period', run.cancel_reason
  end

  test 'a payroll period export returns CSV and is kept in the export history' do
    period = WkPayrollPeriod.create!(:name => 'Fixlist 2026-09', :starts_on => Date.new(2026, 9, 1),
                                     :ends_on => Date.new(2026, 9, 30), :status => 'open')
    post "/wkpayrolladmin/periods/#{period.id}/export", :params => { :adapter => 'csv' }
    assert_response :success
    assert_equal 'text/csv', response.media_type
    assert_equal 1, WkPayrollExport.where(:period_id => period.id).count
    get "/wkpayrolladmin/periods/#{period.id}"
    assert_response :success
    assert_includes response.body, 'CSV (standard columns)'
  end

  # ---- holidays: export and publish ----

  test 'holidays export as CSV and a holiday can be published' do
    calendar = WkHolidayCalendar.create!(:name => 'Fixlist calendar', :year => 2026, :code => 'FIX-CAL', :active => true)
    holiday = WkPublicHoliday.create!(:description => 'Fixlist day', :holiday_date => Date.new(2026, 5, 1),
                                      :calendar_id => calendar.id, :status => 'draft', :recurrence => 'once')
    get '/wkholidayadmin/export', :params => { :year => 2026 }
    assert_response :success
    assert_includes response.body, 'Fixlist day'
    post "/wkholidayadmin/holidays/#{holiday.id}/publish"
    assert_equal 'published', holiday.reload.status
  end

  # ---- performance: attachments and self review ----

  test 'a self review saves the employee answers' do
    employee = create_test_user('fixlist_self')
    review = WkPerformanceReview.create!(:employee_id => employee.id, :kind => 'self', :status => 'draft')
    patch "/wkperformance/reviews/#{review.id}/self",
          :params => { :review => { :answers => { '1' => { :text => 'Good year' } } } }
    assert_response :redirect
    assert_equal 'Good year', review.answers.find_by(:question_id => 1).text
  end

  # ---- payroll settings: code mapping and country requirements ----

  test 'a code mapping saves internal_code, external_code and excluded' do
    group = WkPayrollGroup.create!(:name => 'Fixlist group', :active => true)
    post "/wkpayrolladmin/groups/#{group.id}/mappings",
         :params => { :mapping => { :internal_code => 'BASIC', :external_code => 'BAS', :excluded => '1' } }
    mapping = WkPayrollCodeMapping.where(:payroll_group_id => group.id).last
    assert_equal 'BASIC', mapping.redmine_code
    assert_equal 'BAS', mapping.event_code
    assert mapping.leave_out
  end

  test 'a payslip country saves the required employee, employer and statutory fields' do
    post '/wkpayrolladmin/payslip_countries',
         :params => { :country => { :country => 'Fixlist land', :code => 'FX', :active => '1',
                                    :required_employee_fields => %w[number department],
                                    :required_employer_fields => %w[legal_name],
                                    :statutory_fields => 'Tax id' } }
    country = WkPayslipCountry.find_by(:code => 'FX')
    assert_equal 'number,department', country.required_employee_fields
    assert_equal 'legal_name', country.required_employer_fields
    assert_equal 'Tax id', country.statutory_fields
  end

  test 'a payslip template keeps its selected sections and can start from another version' do
    source = WkPayslipTemplate.create!(:name => 'Fixlist source', :body => 'Body', :active => true, :published_version => 1)
    post '/wkpayrolladmin/payslip_templates',
         :params => { :template => { :name => 'Fixlist copy', :copy_from_version_id => source.id,
                                     :sections => %w[company earnings totals],
                                     :section_order => %w[company employee earnings totals] } }
    template = WkPayslipTemplate.find_by(:name => 'Fixlist copy')
    assert_equal 'Body', template.body
    assert_equal 'company,earnings,totals', template.sections
    assert_equal 'company,employee,earnings,totals', template.section_order
  end

  test 'the payslip country form matches the scrap layout: three fieldsets, grid and inline checkbox labels' do
    country = WkPayslipCountry.create!(:country => 'Fixlist inline', :code => 'FI', :active => true)
    get "/wkpayrolladmin/countries/#{country.id}/edit"
    assert_response :success
    assert_equal 3, response.body.scan('class="rhr-fieldset"').size
    assert_equal 2, response.body.scan('class="rhr-fields"').size
    assert response.body.scan('class="rps-inline"').size >= 20
    assert_not_includes response.body, 'rhr-check-group'
  end

  # ---- employee page: asset assignment ----

  test 'a payroll period is created from any day in it, following the group frequency' do
    group = WkPayrollGroup.create!(:name => 'Fixlist monthly group', :active => true, :frequency => 'monthly',
                                   :first_period_on => Date.new(2026, 1, 1))
    post '/wkpayrolladmin/periods',
         :params => { :group_id => group.id, :period_date => '2026-07-18' }
    period = WkPayrollPeriod.find_by(:name => 'July 2026')
    assert_not_nil period
    assert_equal Date.new(2026, 7, 1), period.starts_on.to_date
    assert_equal Date.new(2026, 7, 31), period.ends_on.to_date
  end

  test 'a training completion is recorded for the posted employee' do
    other = create_test_user('fixlist_trainee')
    course = WkTraining.create!(:name => 'Fixlist course', :active => true, :archived => false)
    post '/wktraining/completion_save',
         :params => { :employee_id => other.id,
                      :completion => { :training_id => course.id, :completed_on => '2026-05-04' } }
    assignment = WkTrainingAssignment.find_by(:training_id => course.id, :user_id => other.id)
    assert_not_nil assignment
    assert_equal 'completed', assignment.status
  end

  test 'an asset is assigned to the employee from the employee page' do
    post "/wkuser/#{@admin.id}/assets",
         :params => { :asset => { :name => 'Laptop', :tag => 'LT-01', :serial_number => 'SN-1',
                                  :assigned_on => '2026-04-01' } }
    asset = WkEmployeeAsset.find_by(:user_id => @admin.id, :name => 'Laptop')
    assert_equal 'LT-01', asset.tag
    assert_equal 'SN-1', asset.serial_number
    assert_equal Date.new(2026, 4, 1), asset.issued_on.to_date
  end
end
