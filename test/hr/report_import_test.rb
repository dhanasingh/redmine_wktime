require_relative '../wktime_test_helper'

class WkReportImportTest < WktimeTestCase
  def context
    { :as_of => Date.new(2026, 12, 31), :from => Date.new(2026, 1, 1), :to => Date.new(2026, 12, 31),
      :department_id => nil, :location_id => nil }
  end

  test 'every report builds and returns rows matching its column count' do
    create_test_user('rep_emp', false, 'E9001')
    WkHrReport.all.each do |report|
      rows = WkHrReport.rows(report, context)
      assert_kind_of Array, rows, "#{report.slug} must return an array"
      rows.each do |row|
        assert_equal report.columns.size, row.size, "#{report.slug} row width"
      end
    end
  end

  test 'the planner utilization report lists the booked hours of the period' do
    employee = create_test_user('rp_rep_emp')
    WkLeaveCalendar.create!(:name => 'Std 8h', :working_days => '1,2,3,4,5', :hours_per_day => 8, :active => true) unless WkLeaveCalendar.exists?(:name => 'Std 8h')
    WkPlannerCapacity.reset_cache!
    WkResourceBooking.create!(:user_id => employee.id, :item_type => 'meeting', :title => 'Planning',
                              :start_at => Time.zone.local(2026, 12, 14, 9, 0),
                              :end_at => Time.zone.local(2026, 12, 14, 17, 0))
    ctx = { :as_of => Date.new(2026, 12, 31), :from => Date.new(2026, 12, 14), :to => Date.new(2026, 12, 18),
            :department_id => nil, :location_id => nil }
    rows = WkHrReport.rows(WkHrReport.find('rp_resource_utilization'), ctx)
    row = rows.detect { |r| r.first == employee.name }
    assert_not_nil row
    assert_in_delta 8.0, row[2], 0.01
    assert_equal 'Underused', row[5]

    [15, 16].each do |day|
      WkResourceBooking.create!(:user_id => employee.id, :item_type => 'meeting', :title => "Day #{day}",
                                :start_at => Time.zone.local(2026, 12, day, 9, 0),
                                :end_at => Time.zone.local(2026, 12, day, 17, 0))
    end
    rows = WkHrReport.rows(WkHrReport.find('rp_resource_utilization'), ctx)
    row = rows.detect { |r| r.first == employee.name }
    assert_in_delta 24.0, row[2], 0.01
    assert_equal '60.0 %', row[4]
    assert_equal 'OK', row[5]
  end

  test 'the planner fill rate report divides the booked hours by the team capacity' do
    employee = create_test_user('rp_fill_emp')
    project = Project.where(:identifier => 'hr-fill-project').first ||
              Project.new(:name => 'HR fill project', :identifier => 'hr-fill-project', :is_public => true).tap { |p| save_ignoring_fts(p) }
    WkLeaveCalendar.create!(:name => 'Std 8h', :working_days => '1,2,3,4,5', :hours_per_day => 8, :active => true) unless WkLeaveCalendar.exists?(:name => 'Std 8h')
    WkPlannerCapacity.reset_cache!
    WkResourceBooking.create!(:user_id => employee.id, :item_type => 'issue', :title => 'Fill',
                              :project_id => project.id,
                              :start_at => Time.zone.local(2026, 12, 14, 9, 0),
                              :end_at => Time.zone.local(2026, 12, 14, 13, 0))
    ctx = { :as_of => Date.new(2026, 12, 31), :from => Date.new(2026, 12, 14), :to => Date.new(2026, 12, 14),
            :department_id => nil, :location_id => nil }
    rows = WkHrReport.rows(WkHrReport.find('rp_project_fill_rate'), ctx)
    row = rows.detect { |r| r.first == 'HR fill project' }
    assert_not_nil row
    assert_in_delta 4.0, row[2], 0.01
    assert_in_delta 8.0, row[3], 0.01
    assert_equal '50.0 %', row[4]
  end

  test 'headcount report counts the active employees' do
    create_test_user('hc_emp')
    report = WkHrReport.find('headcount_by_status')
    rows = WkHrReport.rows(report, context)
    assert rows.any?, 'headcount report should list at least the active status row'
  end

  test 'departments importer creates a department and skips empty names' do
    result = WkHrImport.run(WkHrImport.find('departments'), [{ 'name' => 'Sales Europe', 'status' => 'active' },
                                                             { 'name' => '', 'status' => 'active' }])
    assert_equal 1, result[:created]
    assert_equal 1, result[:skipped]
    assert WkCrmEnumeration.exists?(:enum_type => 'DP', :name => 'Sales Europe')
  end

  test 'employment changes importer records one history row per changed field' do
    employee = create_test_user('chg_emp', false, 'E9100')
    result = WkHrImport.run(WkHrImport.find('employment_changes'),
                            [{ 'employee_number' => 'E9100', 'effective_from' => '2026-04-01', 'reason' => 'transfer',
                               'employment_type' => 'full_time' }])
    assert_equal 1, result[:created]
    change = WkEmploymentChange.where(:user_id => employee.id).last
    assert_equal 'employment_type', change.field_name
    assert_equal 'full_time', change.new_value
  end

  test 'leave types importer creates the backing issue when none exists' do
    ensure_issue_fixtures
    result = WkHrImport.run(WkHrImport.find('leave_types'), [{ 'code' => 'ANNUALX', 'name' => 'Annual leave X',
                                                              'is_paid' => 'true', 'status' => 'active' }])
    assert_equal 1, result[:created]
    issue = Issue.where(:subject => 'Annual leave X').first
    assert_not_nil issue
    assert WkLeaveTypeSetting.exists?(:issue_id => issue.id)
  end

  test 'announcements importer creates the announcement and skips a blank title' do
    result = WkHrImport.run(WkHrImport.find('announcements'),
                            [{ 'title' => 'Travel policy', 'body' => 'Read it', 'audience_kind' => 'all',
                               'requires_acknowledgement' => 'yes', 'publish_at' => '' },
                             { 'title' => '', 'body' => 'No title', 'audience_kind' => 'all' }])
    assert_equal 1, result[:created]
    assert_equal 1, result[:skipped]
    announcement = WkAnnouncement.find_by(:title => 'Travel policy')
    assert_not_nil announcement
    assert_equal 'published', announcement.status
    assert announcement.requires_acknowledgement
  end

  test 'announcements importer adds the audience rows for a scoped audience' do
    department = WkCrmEnumeration.create!(:enum_type => 'DP', :name => 'Announcement Dept')
    result = WkHrImport.run(WkHrImport.find('announcements'),
                            [{ 'title' => 'Dept news', 'body' => 'Body', 'audience_kind' => 'department',
                               'department_codes' => 'Announcement Dept|', 'publish_at' => '' }])
    assert_equal 1, result[:created]
    announcement = WkAnnouncement.find_by(:title => 'Dept news')
    assert_equal 'department', announcement.audience_kind
    assert_equal [department.id], announcement.audiences.pluck(:audience_id)
  end

  test 'claim lines roll up into the claim total' do
    employee = create_test_user('claim_emp')
    claim = WkExpenseReport.create!(:user_id => employee.id, :title => 'Trip', :total => 0, :status => 'draft')
    WkExpenseClaimLine.create!(:report_id => claim.id, :description => 'Taxi', :amount => 120)
    WkExpenseClaimLine.create!(:report_id => claim.id, :description => 'Hotel', :amount => 380)
    WkExpenseClaimLine.rollup(claim.id)
    assert_equal 500.0, claim.reload.total.to_f
  end

  test 'an approved claim settles the linked advance' do
    employee = create_test_user('adv_emp')
    advance = WkExpenseAdvance.create!(:user_id => employee.id, :purpose => 'Trip', :amount => 500, :status => 'approved')
    claim = WkExpenseReport.create!(:user_id => employee.id, :title => 'Trip claim', :total => 500,
                                    :status => 'approved', :advance_id => advance.id)
    WkexpenseadminController.new.send(:settle_advance, claim)
    assert_equal 'settled', advance.reload.status
  end

  test 'requisition approval rule all needs every approval' do
    requisition = WkRecruitmentRequisition.create!(:title => 'Dev', :status => 'pending_approval', :approval_rule => 'all')
    first = WkRecruitmentApproval.create!(:requisition_id => requisition.id, :approver_id => @admin.id, :status => 'pending')
    second = WkRecruitmentApproval.create!(:requisition_id => requisition.id, :approver_id => create_test_user('ap2').id, :status => 'pending')
    controller = WkrecruitmentController.new
    first.update(:status => 'approved')
    controller.send(:apply_approval_rule, requisition)
    assert_equal 'pending_approval', requisition.reload.status
    second.update(:status => 'approved')
    controller.send(:apply_approval_rule, requisition)
    assert_equal 'open', requisition.reload.status
  end

  test 'computed compensation amount for percent, formula and input' do
    percent = WkCompensationComponent.new(:calculation => 'percent', :percent => 20, :percent_of => 'base')
    formula = WkCompensationComponent.new(:calculation => 'formula', :formula => 'base * 0.1 + 100')
    input = WkCompensationComponent.new(:calculation => 'fixed', :default_amount => 0, :rate => 25, :input_code => 'hours')
    broken = WkCompensationComponent.new(:calculation => 'formula', :formula => 'base * ')
    assert_equal 1000.0, percent.amount_for(5000)
    assert_equal 600.0, formula.amount_for(5000)
    assert_equal 100.0, input.amount_for(5000, { 'hours' => 4 })
    assert_nil broken.amount_for(5000)
  end
end
