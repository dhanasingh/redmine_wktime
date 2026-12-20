require_relative '../wktime_test_helper'
require 'rake'
load File.expand_path('../../lib/tasks/wktime_sample_data.rake', __dir__)

class HrSampleDataTest < WktimeTestCase
  def counts
    {
      :public_holidays => WkPublicHoliday.count, :holiday_groups => WkHolidayGroup.count,
      :holiday_calendars => WkHolidayCalendar.count, :announcements => WkAnnouncement.count,
      :hr_documents => WkHrDocument.count, :performance_cycles => WkPerformanceCycle.count,
      :performance_goals => WkPerformanceGoal.count, :performance_reviews => WkPerformanceReview.count,
      :performance_plans => WkPerformancePlan.count,
      :recruitment_stages => WkRecruitmentStage.count,
      :recruitment_requisitions => WkRecruitmentRequisition.count,
      :recruitment_candidates => WkRecruitmentCandidate.count,
      :recruitment_applications => WkRecruitmentApplication.count,
      :compensation_components => WkCompensationComponent.count,
      :compensation_structures => WkCompensationStructure.count,
      :compensation_revisions => WkCompensationRevision.count,
      :payroll_groups => WkPayrollGroup.count, :payslip_entities => WkPayslipEntity.count,
      :payslip_templates => WkPayslipTemplate.count, :payslip_countries => WkPayslipCountry.count,
      :payroll_periods => WkPayrollPeriod.count, :payroll_runs => WkPayrollRun.count,
      :payslips => WkPayslip.count, :payslip_lines => WkPayslipLine.count,
      :hr_roles => WkHrRole.count, :hr_role_assignments => WkHrRoleAssignment.count,
      :hr_webhooks => WkHrWebhook.count, :timesheet_requests => WkTimesheetRequest.count,
      :attendance_corrections => WkAttendanceCorrection.count, :hr_audit_logs => WkHrAuditLog.count
    }
  end

  test 'the sample data task seeds HR operations records and is idempotent' do
    before = counts
    capture_io { WktimeSampleData.run }
    after_first = counts
    counts.each_key do |key|
      assert_operator after_first[key], :>, before[key], "#{key} was not seeded"
    end

    capture_io { WktimeSampleData.run }
    assert_equal after_first, counts
  end

  test 'the seeded payslips and payroll run totals are consistent' do
    capture_io { WktimeSampleData.run }
    slip = WkPayslip.order(:id).first
    assert_not_nil slip
    assert_equal (slip.gross - slip.deductions).round(2), slip.net.round(2)
    run = WkPayrollRun.order(:id).first
    assert_equal WkPayslip.where(:period_name => slip.period_name).count, run.employee_count
  end

  test 'the seeded access role carries the full permission checklist' do
    capture_io { WktimeSampleData.run }
    role = WkHrRole.find_by(:name => 'HR Administrator')
    assert_not_nil role
    assert_equal WkaccessHelper::PERMISSIONS.size, role.permissions.split("\n").size
  end

  test 'the seeded onboarding tasks carry an owner and the policy grace / auto-close values' do
    capture_io { WktimeSampleData.run }
    tasks = WkOnboardingTask.where(:user_id => User.active.order(:id).limit(3).pluck(:id))
    assert tasks.any?, 'no onboarding tasks were seeded'
    tasks.each { |t| assert t.owner.present?, "task #{t.name} has no owner" }

    policy = WkAttendancePolicy.find_by(:code => 'DEMO-STD')
    assert_not_nil policy
    assert_equal 10, policy.grace_minutes
    assert_equal 12, policy.auto_close_hours

    # A blank owner on an existing row is filled in, a set one is left alone.
    blank = WkOnboardingTask.find_by(:user_id => tasks.first.user_id)
    blank.update_column(:owner, nil)
    capture_io { WktimeSampleData.run }
    assert_equal blank.reload.category, blank.owner
  end
end
