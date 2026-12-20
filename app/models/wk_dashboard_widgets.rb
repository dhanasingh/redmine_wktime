# One dashboard card's data as label/value rows, so a card can be fetched on
# its own (the engine's data-src), paged, and exported as CSV or PDF without
# the whole dashboard. Every key of WkDashboardLayout::WIDGETS is answered.
class WkDashboardWidgets
  PER_PAGE = 10

  # Widget title: the locale label when there is one, else the built-in title.
  def self.title(key)
    label = I18n.t('label_wk_dash_' + key.to_s, :default => '')
    label.presence || TITLES[key] || key.to_s.humanize
  end

  TITLES = {
    'apply_leave' => 'Apply for leave',
    'appraisal_progress' => 'Appraisal progress',
    'document_expiry' => 'Documents expiring',
    'exec_by_department' => 'Workforce by department',
    'exec_expense_trend' => 'Expense trend',
    'exec_headcount_trend' => 'Headcount trend',
    'exec_leave_trend' => 'Leave trend',
    'exec_org_growth' => 'Organisation growth',
    'exec_payroll_cost' => 'Payroll cost',
    'exec_performance' => 'Performance',
    'exec_rating_distribution' => 'Rating distribution',
    'exec_recruitment' => 'Recruitment',
    'exec_retention' => 'Retention rate',
    'exec_salary_trend' => 'Salary trend',
    'exec_turnover' => 'Employee turnover',
    'exec_workforce_total' => 'Total workforce',
    'expenses_overview' => 'Expense claims (last 6 months)',
    'hr_activity' => 'Recent HR activity',
    'leave_history' => 'My leave history',
    'leave_overview' => 'Leave overview',
    'leave_today' => 'On leave today',
    'legacy_announcements' => 'Announcements',
    'legacy_holidays_upcoming' => 'Upcoming holidays',
    'legacy_leave_approvals' => 'My leave requests waiting',
    'legacy_my_profile' => 'My profile',
    'legacy_recruitment_open_requisitions' => 'Open requisitions',
    'legacy_training_due' => 'My training',
    'my_appraisal' => 'My appraisal',
    'my_attendance' => 'My attendance this month',
    'my_documents' => 'My documents',
    'my_expenses' => 'My expenses',
    'my_goals' => 'My goals',
    'my_leave_balance' => 'My leave balances',
    'my_notifications' => 'My notifications',
    'my_payslips' => 'My payslips',
    'onboarding_status' => 'Onboarding status',
    'ops_alerts' => 'Open alerts',
    'ops_data_completion' => 'Employee data completion',
    'ops_document_completion' => 'Document completion',
    'ops_expiring_contracts' => 'Expiring contracts',
    'ops_holiday_overview' => 'Holiday overview',
    'ops_offboarding' => 'Offboarding tasks',
    'ops_onboarding' => 'Onboarding tasks',
    'ops_pending_tasks' => 'Queue',
    'ops_policy_acknowledgement' => 'Policy acknowledgement',
    'payroll_deductions' => 'Employee deductions',
    'payroll_department_cost' => 'Payroll cost by department',
    'payroll_employer' => 'Employer contributions',
    'payroll_exceptions' => 'Payroll exceptions',
    'payroll_gross' => 'Gross salary',
    'payroll_net' => 'Net salary',
    'payroll_pending_approvals' => 'Runs waiting for approval',
    'payroll_status' => 'Payroll run status',
    'payroll_total' => 'Total payroll cost',
    'payroll_trend' => 'Payroll trend',
    'payslip_status' => 'Payslip status',
    'pending_approvals' => 'Pending approvals',
    'perf_active_cycles' => 'Active appraisal cycles',
    'perf_department_comparison' => 'Department performance',
    'perf_goal_completion' => 'Goal completion',
    'perf_improvement_plans' => 'Active improvement plans',
    'perf_kpi_achievement' => 'KPI achievement',
    'perf_manager_review' => 'Manager review status',
    'perf_overdue' => 'Overdue appraisals',
    'perf_pending_reviews' => 'Pending reviews',
    'perf_rating_distribution' => 'Rating distribution',
    'perf_salary_recommendations' => 'Salary revision recommendations',
    'perf_self_assessment' => 'Self-assessment status',
    'rec_hiring_trend' => 'Hiring trend',
    'rec_interviews' => 'Upcoming interviews',
    'rec_offers_accepted' => 'Offers accepted',
    'rec_offers_released' => 'Offers released',
    'rec_open_positions' => 'Open positions',
    'rec_pipeline' => 'Application pipeline',
    'rec_rejected' => 'Rejected applications',
    'rec_sources' => 'Candidate sources',
    'rec_tasks' => 'Pending recruitment tasks',
    'rec_time_to_hire' => 'Time to hire',
    'rec_total_applicants' => 'Applicants',
    'recruitment_summary' => 'Recruitment summary',
    'reimbursement_pending' => 'Reimbursements to pay',
    'salary_revisions' => 'Salary revisions',
    'team_activity' => 'Team activity',
    'team_anniversaries' => 'Team work anniversaries',
    'team_appraisal_tasks' => 'Appraisal tasks',
    'team_attendance' => 'Team attendance today',
    'team_availability' => 'Team availability',
    'team_birthdays' => 'Team birthdays',
    'team_count' => 'Team members',
    'team_expense_approvals' => 'Expense claims to approve',
    'team_goal_progress' => 'Team goal progress',
    'team_leave_approvals' => 'Leave requests to approve',
    'team_leave_calendar' => 'Team leave calendar',
    'team_onboarding' => 'Team onboarding',
    'team_performance' => 'Team performance',
    'upcoming_birthdays' => 'Upcoming birthdays',
    'upcoming_events' => 'Upcoming events',
    'wf_open_conflicts' => 'Open leave conflicts',
    'wf_overallocated' => 'Overallocated in the next 4 weeks',
    'wf_team_load' => 'Team workload this week',
    'wf_utilization' => 'Team utilization this week',
    'work_anniversaries' => 'Work anniversaries',
    'workforce_by_department' => 'Workforce by department',
    'workforce_by_status' => 'Workforce by status',
    'workforce_exits' => 'Exits',
    'workforce_gender' => 'Workforce by gender',
    'workforce_new_joiners' => 'New joiners',
    'workforce_total' => 'Total employees'
  }.freeze

  # rows(dashboard, widget, metrics, page: nil) returns
  # { :title => ..., :rows => [[label, value], ...], :page => n, :pages => n }
  # with the rows of the requested page only (all rows when there is one page).
  def self.rows(dashboard, widget, metrics, page: nil)
    all = all_rows(widget.to_s, metrics)
    pages = [((all.size + PER_PAGE - 1) / PER_PAGE), 1].max
    current = page.to_i
    current = 1 if current < 1 || current > pages
    shown = pages > 1 ? all.slice((current - 1) * PER_PAGE, PER_PAGE) || [] : all
    { :title => title(widget.to_s), :rows => shown, :page => current, :pages => pages }
  end

  # Every row of the widget, ignoring paging (the CSV/PDF export).
  def self.all_rows(widget, metrics)
    case widget
    when 'apply_leave'
      [['Leave types available', metrics.my_leave_balances.size]]
    when 'appraisal_progress'
      metrics.performance_cycle_progress.map { |row| [row[:cycle], "#{row[:done]} / #{row[:total]} · #{row[:percent]}%"] }
    when 'document_expiry'
      metrics.expiring_document_rows.map { |r| [r[:employee], "#{r[:title]} · #{r[:expires_on]}"] }
    when 'exec_by_department'
      rows, total = metrics.workforce_by_department; rows + [['Total', total]]
    when 'exec_expense_trend'
      metrics.expense_by_month.map { |month, total| [month.strftime('%b %Y'), total.round(2)] }
    when 'exec_headcount_trend'
      metrics.headcount_trend.map { |month, count| [month.strftime('%b %Y'), count] }
    when 'exec_leave_trend'
      metrics.leave_days_by_month.map { |month, days| [month.strftime('%b %Y'), days] }
    when 'exec_org_growth'
      [['Head count growth %', metrics.headcount_growth_percent]]
    when 'exec_payroll_cost'
      [['Payroll cost', metrics.payroll_cost]]
    when 'exec_performance'
      [['Average rating', metrics.average_rating]]
    when 'exec_rating_distribution'
      metrics.performance_rating_distribution
    when 'exec_recruitment'
      [['Open positions', metrics.open_requisitions], ['Candidates in pipeline', metrics.applications_in_pipeline],
       ['Hires in period', metrics.hires_in_period]]
    when 'exec_retention'
      [['Retention rate %', metrics.retention_percent]]
    when 'exec_salary_trend'
      metrics.salary_trend.map { |month, total| [month.strftime('%b %Y'), total.round(0)] }
    when 'exec_turnover'
      [['Employee turnover %', metrics.turnover_percent], ['Exits in period', metrics.exits]]
    when 'exec_workforce_total'
      [['Total workforce', metrics.headcount], ['Hires in period', metrics.hires]]
    when 'expenses_overview'
      [['Reimbursements to pay', metrics.reimbursements_to_pay], ['Approved claims to pay', metrics.approved_claims_to_pay]]
    when 'hr_activity'
      metrics.recent_activity_rows.map { |r| [r[:action], "#{r[:at]} · #{r[:details]}"] }
    when 'leave_history'
      metrics.my_leave_history.map { |r| [r[:from].to_s, "#{r[:to]} · #{r[:status]}"] }
    when 'leave_overview'
      metrics.leave_status_counts.to_a
    when 'leave_today'
      metrics.leave_today_rows.map { |r| [r[:employee], "#{r[:from]} – #{r[:to]}"] }
    when 'legacy_announcements'
      metrics.recent_announcements.map { |a| [a.title.to_s, a.created_at.to_date.to_s] }
    when 'legacy_holidays_upcoming'
      metrics.upcoming_holidays.map { |h| [h.description.to_s, h.holiday_date.to_s] }
    when 'legacy_leave_approvals'
      [['My pending leave requests', metrics.my_pending_leave.count]]
    when 'legacy_my_profile'
      [['Employee number', metrics.my_wk_user&.employee_id], ['Joined', metrics.my_wk_user&.join_date]]
    when 'legacy_recruitment_open_requisitions'
      metrics.open_requisition_rows.map { |r| [r[:title], r[:target_start].to_s] }
    when 'legacy_training_due'
      [['My open training assignments', metrics.my_training_due.count]]
    when 'my_appraisal'
      review = metrics.my_review; [['My last appraisal', review.nil? ? 'none' : "#{review.cycle&.name} · #{review.status}"]]
    when 'my_attendance'
      [['My attendance this month', metrics.my_attendance_month]]
    when 'my_documents'
      [['My documents', metrics.my_documents.count]]
    when 'my_expenses'
      [['My expense reports', metrics.my_expense_reports.count]]
    when 'my_goals'
      metrics.my_goals.map { |g| [g.title.to_s, "#{g.progress}%"] }
    when 'my_leave_balance'
      metrics.my_leave_balances
    when 'my_notifications'
      [['Announcements awaiting my acknowledgement', metrics.my_unread_announcements.count]]
    when 'my_payslips'
      [['My payslips', metrics.my_payslips.count]]
    when 'onboarding_status'
      [['Open checklist tasks', metrics.open_checklist_tasks], ['Overdue checklist tasks', metrics.overdue_checklist_tasks]]
    when 'ops_alerts'
      metrics.open_conflicts_rows.map { |r| [r[:employee], "#{r[:kind]} · #{r[:severity]}"] }
    when 'ops_data_completion'
      metrics.incomplete_profile_rows.map { |r| [r[:employee], r[:missing]] }
    when 'ops_document_completion'
      [['Documents expiring in 30 days', metrics.expiring_documents]]
    when 'ops_expiring_contracts'
      metrics.expiring_contract_rows.map { |r| [r[:employee], r[:date].to_s] }
    when 'ops_holiday_overview'
      [['Holidays this year', metrics.holiday_overview[:count]], ['Next holiday', metrics.holiday_overview[:next_date].to_s]]
    when 'ops_offboarding'
      [['Pending offboarding tasks', metrics.offboarding_task_count]]
    when 'ops_onboarding'
      [['Open onboarding tasks', metrics.open_checklist_tasks], ['Overdue', metrics.overdue_checklist_tasks]]
    when 'ops_pending_tasks'
      [['Leave requests waiting', metrics.pending_leave_requests], ['Attendance corrections waiting', metrics.pending_corrections], ['Timesheet requests waiting', metrics.pending_timesheets], ['Requisition approvals waiting', metrics.pending_requisition_approvals]]
    when 'ops_policy_acknowledgement'
      [['Announcements awaiting acknowledgement', metrics.announcements_awaiting_acknowledgement]]
    when 'payroll_deductions'
      [['Employee deductions', metrics.employee_deductions]]
    when 'payroll_department_cost'
      metrics.payroll_cost_by_department
    when 'payroll_employer'
      [['Employer contributions', metrics.employer_contributions]]
    when 'payroll_exceptions'
      metrics.payroll_exception_rows.map { |r| [r[:employee], "#{r[:period]} · gross #{r[:gross]} · net #{r[:net]}"] }
    when 'payroll_gross'
      [['Gross salary', metrics.gross_salary]]
    when 'payroll_net'
      [['Net salary', metrics.net_salary]]
    when 'payroll_pending_approvals'
      metrics.payroll_runs_waiting.map { |run| [run.period&.name.to_s.presence || "Run #{run.id}", run.status.to_s] }
    when 'payroll_status'
      metrics.payroll_runs_by_status
    when 'payroll_total'
      [['Total payroll cost', metrics.payroll_cost]]
    when 'payroll_trend'
      metrics.payroll_cost_by_period.map { |period, total| [period, total.to_f.round(2)] }
    when 'payslip_status'
      metrics.payslips_by_status
    when 'pending_approvals'
      [['Leave requests', metrics.pending_leave_requests], ['Attendance corrections', metrics.pending_corrections], ['Timesheet requests', metrics.pending_timesheets], ['Requisition approvals', metrics.pending_requisition_approvals]]
    when 'perf_active_cycles'
      metrics.performance_active_cycles.map { |cycle| [cycle.name, "#{cycle.starts_on} – #{cycle.ends_on}"] }
    when 'perf_department_comparison'
      metrics.performance_department_ratings
    when 'perf_goal_completion'
      metrics.performance_goal_status_counts
    when 'perf_improvement_plans'
      metrics.performance_active_plans.map { |row| [row[:employee], "#{row[:title]} · #{row[:progress]}% · ends #{row[:ends_on]}"] }
    when 'perf_kpi_achievement'
      value = metrics.performance_kpi_achievement
      value.nil? ? [['KPI achievement', 'No assessed reviews with weighted goals in this period.']] : [['KPI achievement %', value]]
    when 'perf_manager_review'
      metrics.performance_cycle_progress('manager').map { |row| [row[:cycle], "#{row[:done]} / #{row[:total]} · #{row[:percent]}%"] }
    when 'perf_overdue'
      metrics.performance_overdue_review_rows.map do |row|
        [row[:employee], "#{row[:cycle]} · #{row[:kind]} · #{row[:days]} days overdue"]
      end
    when 'perf_pending_reviews'
      metrics.performance_pending_by_kind.map { |kind, count| [kind.to_s.capitalize, count] }
    when 'perf_rating_distribution'
      metrics.performance_rating_distribution
    when 'perf_salary_recommendations'
      metrics.performance_pending_recommendations.map { |rec| [rec.employee&.name.to_s, rec.outcome.to_s] }
    when 'perf_self_assessment'
      metrics.performance_cycle_progress('self').map { |row| [row[:cycle], "#{row[:done]} / #{row[:total]} · #{row[:percent]}%"] }
    when 'rec_hiring_trend'
      metrics.recruitment_hiring_trend.map { |month, applied, hired| [month.strftime('%b %Y'), "applications #{applied}, hires #{hired}"] }
    when 'rec_interviews'
      metrics.recruitment_interview_rows.map do |row|
        [row[:candidate], "#{row[:requisition]} · #{row[:when]&.strftime('%Y-%m-%d %H:%M')}"]
      end
    when 'rec_offers_accepted'
      [['Offers accepted', metrics.recruitment_offers_accepted]]
    when 'rec_offers_released'
      [['Offers released', metrics.recruitment_offers_released]]
    when 'rec_open_positions'
      [['Open positions', metrics.recruitment_open_headcount],
       ['Requisitions', metrics.recruitment_open_requisitions.size]]
    when 'rec_pipeline'
      metrics.recruitment_pipeline.map do |row|
        [row[:name], row[:percent].nil? ? row[:count].to_s : "#{row[:count]} (#{row[:percent]} %)"]
      end
    when 'rec_rejected'
      [['Rejected applications', metrics.recruitment_rejected_count]]
    when 'rec_sources'
      metrics.recruitment_source_counts
    when 'rec_tasks'
      metrics.recruitment_stale_rows.map { |row| [row[:candidate], "#{row[:stage]} for #{row[:days]} days – #{row[:requisition]}"] }
    when 'rec_time_to_hire'
      days = metrics.recruitment_time_to_hire
      days.nil? ? [['Time to hire', 'No hires in this period yet.']] : [['Average days to hire', days]]
    when 'rec_total_applicants'
      [['Applications in progress', metrics.recruitment_active_applications.size]]
    when 'recruitment_summary'
      [['Open positions', metrics.open_requisitions], ['Candidates in pipeline', metrics.applications_in_pipeline], ['Hires in period', metrics.hires_in_period]]
    when 'reimbursement_pending'
      [['Reimbursements to pay', metrics.reimbursements_to_pay], ['Approved claims to pay', metrics.approved_claims_to_pay]]
    when 'salary_revisions'
      metrics.salary_revision_rows.map { |r| [r[:employee], "#{r[:date]} · #{r[:amount]}"] }
    when 'team_activity'
      metrics.recent_activity_rows(10, metrics.team_user_ids).map { |r| [r[:action], "#{r[:at]} · #{r[:details]}"] }
    when 'team_anniversaries'
      metrics.anniversary_rows(:join, nil, metrics.team_user_ids).map { |r| [r[:name], r[:date].to_s] }
    when 'team_appraisal_tasks'
      [['Open team reviews', metrics.team_open_reviews.count]]
    when 'team_attendance'
      [['Team attendance records today', metrics.team_attendance_today]]
    when 'team_availability'
      metrics.team_availability_rows.map { |r| [r[:name], "#{r[:utilization]} % · #{r[:free]} h free"] }
    when 'team_birthdays'
      metrics.anniversary_rows(:birth, nil, metrics.team_user_ids).map { |r| [r[:name], r[:date].to_s] }
    when 'team_count'
      [['Team members', metrics.team_user_ids.size]]
    when 'team_expense_approvals'
      metrics.team_pending_expense_rows.map { |r| [r[:employee], "#{r[:title]} · #{r[:total]}"] }
    when 'team_goal_progress'
      metrics.team_goal_progress_rows.map { |r| [r[:employee], "#{r[:title]} · #{r[:progress]}%"] }
    when 'team_leave_approvals'
      metrics.team_pending_leave_rows.map { |r| [r[:employee], "#{r[:from]} – #{r[:to]}"] }
    when 'team_leave_calendar'
      metrics.team_leave_calendar_rows.map { |r| [r[:employee], "#{r[:from]} – #{r[:to]}"] }
    when 'team_onboarding'
      [['Open team onboarding tasks', metrics.team_pending_tasks.count]]
    when 'team_performance'
      [['Average team rating', metrics.average_rating(WkPerformanceReview.where(:employee_id => metrics.team_user_ids))]]
    when 'upcoming_birthdays'
      metrics.anniversary_rows(:birth).map { |r| [r[:name], r[:date].to_s] }
    when 'upcoming_events'
      metrics.upcoming_holidays.map { |h| [h.description.to_s, h.holiday_date.to_s] }
    when 'wf_open_conflicts'
      metrics.workforce_leave_conflicts.map { |conflict| [conflict_title(conflict), conflict.severity.to_s] }
    when 'wf_overallocated'
      metrics.workforce_overallocated.map do |row|
        [row[:name], "#{row[:utilization]} % (#{row[:planned]} h of #{row[:available]} h)"]
      end
    when 'wf_team_load'
      metrics.workforce_team_load.map do |row|
        [row[:name], "allocated #{row[:allocated]} h, over #{row[:over]} h, free #{row[:free]} h, on leave #{row[:on_leave]} h"]
      end
    when 'wf_utilization'
      [['Team utilization %', metrics.workforce_utilization_percent],
       ['Overallocated', metrics.workforce_overallocated_count]]
    when 'work_anniversaries'
      metrics.anniversary_rows(:join).map { |r| [r[:name], r[:date].to_s] }
    when 'workforce_by_department'
      rows, total = metrics.workforce_by_department; rows + [['Total', total]]
    when 'workforce_by_status'
      metrics.workforce_status_counts.to_a
    when 'workforce_exits'
      [['Exits', metrics.exits]]
    when 'workforce_gender'
      metrics.workforce_gender_counts
    when 'workforce_new_joiners'
      [['New joiners', metrics.hires]]
    when 'workforce_total'
      [['Total employees', metrics.headcount]]
    else
      []
    end
  end
end
