# For Daily Work Log
get 'wkdailylog/status', :to => 'wkdailylog#status'
get 'wkdailylog/preview', :to => 'wkdailylog#preview'
get 'wkdailylog/pending', :to => 'wkdailylog#pending'
post 'wkdailylog', :to => 'wkdailylog#create'

# AI Integration (settings verification)
post 'wkaitest/verify', :to => 'wkaitest#verify'
post 'wkaitest/ai_config', :to => 'wkaitest#ai_config'
get 'wkaitest/diagnostics', :to => 'wkaitest#diagnostics'

# AI access (MCP): universal JSON-RPC 2.0 read-only endpoint for any MCP client
post 'wk_mcp', :to => 'wkmcp#handle'
get 'wk_mcp', :to => 'wkmcp#show'
post 'wk_mcp/token', :to => 'wkmcp_token#create', :as => 'wk_mcp_token'

# For Dashboard

get 'wkdashboard', :to => 'wkdashboard#index'

get 'wkdashboard/graph', :to => 'wkdashboard#graph'

get 'wkdashboard/get_graphs', to: 'wkdashboard#get_graphs'

get 'wkdashboard/get_detail_report', to: 'wkdashboard#get_detail_report'

get 'wkdashboard/employee_dashboard', to: 'wkdashboard#employee_dashboard'
get 'wkdashboard/hr_hub', to: 'wkdashboard#hr_hub'

get 'wkdashboard/get_inv_detail_report', to: 'wkdashboard#get_inv_detail_report'

# Time

get 'wktime', :to => 'wktime#index'

get 'wktime/edit', :to => 'wktime#edit'

get 'wktime/:id/edit', :to => 'wktime#edit'

post 'wktime/update', :to => 'wktime#update'

delete 'wktime/:id/destroy', :to => 'wktime#destroy'

get 'wktime/get_issue_loggers', :to => 'wktime#get_issue_loggers'

get 'wktime/planner', :to => 'wktime#planner'

post 'wktime/update_planner_booking', :to => 'wktime#update_planner_booking'

get 'wktime/getissues', :to => 'wktime#getissues'

get 'wktime/getactivities', :to => 'wktime#getactivities'

get 'wktime/getclients', :to => 'wktime#getclients'

get 'wktime/getcustomfieldoptions', :to => 'wktime#getcustomfieldoptions'

get 'wktime/getuserclients', :to => 'wktime#getuserclients'

get 'wktime/getuserissues', :to => 'wktime#getuserissues'

get 'wktime/getusers', :to => 'wktime#getusers'

get 'wktime/get_membersby_group', :to => 'wktime#get_membersby_group'

get 'wktime/deleterow', :to => 'wktime#deleterow'

get 'wktime/export', :to => 'wktime#export'

get 'wktime/get_status', :to => 'wktime#get_status'

get 'wktime/get_tracker', :to => 'wktime#get_tracker'

delete 'wktime/delete_entries', :to => 'wktime#delete_entries'

post 'wktime/send_sub_reminder_email', :to => 'wktime#send_sub_reminder_email'

post 'wktime/send_appr_reminder_email', :to => 'wktime#send_appr_reminder_email'

get 'wktime/testapi', :to => 'wktime#testapi'

get 'wktime/get_projects', :to => 'wktime#get_projects'

get 'update_attendance', :to => 'wktime#update_attendance'

get 'wktime/time_rpt', :to => 'wktime#time_rpt'

get 'wktime/lockte', :to => 'wktime#lockte'

post 'wktime/lockupdate', :to => 'wktime#lockupdate'

# For Time & Expense Supervisor feature

get 'wktime/get_my_report_users', :to => 'wktime#get_my_report_users'

get 'wktime/get_api_users', to: 'wktime#get_api_users'

# Expense

get 'wkexpense', :to => 'wkexpense#index'

get 'wkexpense/edit', :to => 'wkexpense#edit'

get 'wkexpense/:id/edit', :to => 'wkexpense#edit'

post 'wkexpense/update', :to => 'wkexpense#update'

delete 'wkexpense/:id/destroy', :to => 'wkexpense#destroy'

get 'wkexpense/new', :to => 'wkexpense#new'

get 'wkexpense/getusers', :to => 'wkexpense#getusers'

get 'wkexpense/get_membersby_group', :to => 'wkexpense#get_membersby_group'

get 'wkexpense/deleterow', :to => 'wkexpense#deleterow'

get 'wkexpense/export', :to => 'wkexpense#export'

get 'wkexpense/getissues', :to => 'wkexpense#getissues'

get 'wkexpense/getactivities', :to => 'wkexpense#getactivities'

get 'wkexpense/getclients', :to => 'wkexpense#getclients'

get 'wkexpense/getuserclients', :to => 'wkexpense#getuserclients'

get 'wkexpense/getuserissues', :to => 'wkexpense#getuserissues'

post 'wkexpense/send_sub_reminder_email', :to => 'wkexpense#send_sub_reminder_email'

post 'wkexpense/send_appr_reminder_email', :to => 'wkexpense#send_appr_reminder_email'

delete 'wkexpense/delete_entry', :to => 'wkexpense#delete_entry'

delete 'wkexpense/delete_entries', :to => 'wkexpense#delete_entries'

get 'wkexpense/time_rpt', :to => 'wkexpense#time_rpt'

get 'wkexpense/get_currency', :to => 'wkexpense#get_currency'

get 'wkexpense/lockte', :to => 'wkexpense#lockte'

get 'wkexpense/get_projects', :to => 'wkexpense#get_projects'

resources :projects do
	resources :wk_expense_entries, :controller => 'wkexpense' do
		collection do
			get 'reportdetail'
			get 'report'
		end
	end
end

#For Weekly expense report

get 'projects/wk_expense_entries/reportdetail' , :to => 'wkexpense#reportdetail'

get 'projects/wk_expense_entries/report' , :to => 'wkexpense#report'

#For HR Attendance (Leave & Clock)

resources :wk_attendances, :controller => 'wkimportattendance'  do
	collection do
		post 'show'
	end
end

get 'wkattendance', :to => 'wkattendance#index'

post 'wkattendance', :to => 'wkattendance#index'

get 'wkattendance/edit', :to => 'wkattendance#edit'

post 'wkattendance/update', :to => 'wkattendance#update'

get 'wkattendance/get_issues_by_project', :to => 'wkattendance#get_issues_by_project'

get 'wkattendance/get_project_by_issue', :to => 'wkattendance#get_project_by_issue'

get 'wkattendance/clockindex', :to => 'wkattendance#clockindex'

get 'wkattendance/:id/clockedit', :to => 'wkattendance#clockedit'

get 'wkattendance/clockedit', :to => 'wkattendance#clockedit'

get 'wkattendance/get_group_members', :to => 'wkattendance#get_group_members'

get 'wkattendance/get_membersby_group', :to => 'wkattendance#get_membersby_group'

post 'wkattendance/save_clock_in_out', :to => 'wkattendance#save_clock_in_out'

post 'wkattendance/save_bulk_edit', :to => 'wkattendance#save_bulk_edit'

get 'wkattendance/get_clock_hours', :to => 'wkattendance#get_clock_hours'

get 'wkattendance/leavesettings', to: 'wkattendance#leavesettings'

post 'wkattendance/leavesettings', to: 'wkattendance#leavesettings'

get 'wkattendance/run_period_end_process', :to => 'wkattendance#run_period_end_process'

# For HR Public Holiday

get 'wkpublicholiday', :to => 'wkpublicholiday#index'

post 'wkpublicholiday/update', :to => 'wkpublicholiday#update'

#For HR Leave Request

get 'wkleaverequest', :to => 'wkleaverequest#index'
get 'wkleaverequest/my_leave', :to => 'wkleaverequest#my_leave'
get 'wkleaverequest/approvals', :to => 'wkleaverequest#approvals'
get 'wkleaverequest/delegations', :to => 'wkleaverequest#delegations'
# Leave administration

# Attendance administration
get 'wkattendanceadmin', :to => 'wkattendanceadmin#index'
post 'wkattendanceadmin/policies/assign', :to => 'wkattendanceadmin#policy_assign'
post 'wkattendanceadmin/policies/:id/end', :to => 'wkattendanceadmin#policy_end'
get 'wkattendanceadmin/policies', :to => 'wkattendanceadmin#policies'
post 'wkattendanceadmin/policies', :to => 'wkattendanceadmin#policy_save'
delete 'wkattendanceadmin/policies/:id', :to => 'wkattendanceadmin#policy_destroy'
get 'wkattendanceadmin/corrections', :to => 'wkattendanceadmin#corrections'
post 'wkattendanceadmin/corrections/:id/decide', :to => 'wkattendanceadmin#correction_decide'
get 'wkattendanceadmin/team', :to => 'wkattendanceadmin#team'

# Payroll administration
get 'wkpayrolladmin', :to => 'wkpayrolladmin#index'
get 'wkpayrolladmin/groups', :to => 'wkpayrolladmin#groups'
post 'wkpayrolladmin/groups', :to => 'wkpayrolladmin#group_save'
delete 'wkpayrolladmin/groups/:id', :to => 'wkpayrolladmin#group_destroy'
get 'wkpayrolladmin/identifiers', :to => 'wkpayrolladmin#employee_identifiers'
post 'wkpayrolladmin/identifiers', :to => 'wkpayrolladmin#identifier_save'
delete 'wkpayrolladmin/identifiers/:id', :to => 'wkpayrolladmin#identifier_destroy'
get 'wkpayrolladmin/periods', :to => 'wkpayrolladmin#periods'
post 'wkpayrolladmin/periods', :to => 'wkpayrolladmin#period_save'
delete 'wkpayrolladmin/periods/:id', :to => 'wkpayrolladmin#period_destroy'
get 'wkpayrolladmin/runs', :to => 'wkpayrolladmin#runs'
post 'wkpayrolladmin/runs', :to => 'wkpayrolladmin#run_create'
post 'wkpayrolladmin/runs/:id', :to => 'wkpayrolladmin#run_update'
get 'wkpayrolladmin/payslips', :to => 'wkpayrolladmin#payslips'
post 'wkpayrolladmin/payslips', :to => 'wkpayrolladmin#payslip_save'
get 'wkpayrolladmin/payslips/:id/download', :to => 'wkpayrolladmin#payslip_download'
patch 'wkpayrolladmin/payslips/:id', :to => 'wkpayrolladmin#payslip_save'
put 'wkpayrolladmin/payslips/:id', :to => 'wkpayrolladmin#payslip_save'
post 'wkpayrolladmin/payslips/:id/reissue', :to => 'wkpayrolladmin#payslip_reissue'
post 'wkpayrolladmin/payslips/:id/withdraw', :to => 'wkpayrolladmin#payslip_withdraw'
delete 'wkpayrolladmin/payslips/:id', :to => 'wkpayrolladmin#payslip_destroy'
get 'wkpayrolladmin/payslip_templates', :to => 'wkpayrolladmin#payslip_templates'
post 'wkpayrolladmin/payslip_templates', :to => 'wkpayrolladmin#payslip_template_save'
delete 'wkpayrolladmin/payslip_templates/:id', :to => 'wkpayrolladmin#payslip_template_destroy'
get 'wkpayrolladmin/payslip_countries', :to => 'wkpayrolladmin#payslip_countries'
get 'wkpayrolladmin/entities', :to => 'wkpayrolladmin#entities'
get 'wkpayrolladmin/entities/new', :to => 'wkpayrolladmin#entity_new'
get 'wkpayrolladmin/entities/:id/edit', :to => 'wkpayrolladmin#entity_edit'
post 'wkpayrolladmin/entities/:id', :to => 'wkpayrolladmin#entity_save'
post 'wkpayrolladmin/entities', :to => 'wkpayrolladmin#entity_save'
delete 'wkpayrolladmin/entities/:id', :to => 'wkpayrolladmin#entity_destroy'
post 'wkpayrolladmin/payslip_countries', :to => 'wkpayrolladmin#payslip_country_save'
delete 'wkpayrolladmin/payslip_countries/:id', :to => 'wkpayrolladmin#payslip_country_destroy'

# Training sessions
get 'wktraining/catalog', :to => 'wktraining#catalog'
get 'wktraining/team', :to => 'wktraining#team'
get 'wktraining/employees', :to => 'wktraining#employees'
get 'wktraining/sessions', :to => 'wktraining#sessions'
post 'wktraining/sessions', :to => 'wktraining#save_session'
delete 'wktraining/sessions/:id', :to => 'wktraining#destroy_session'

# Onboarding templates
get 'wkonboarding/checklists', :to => 'wkonboarding#checklists'
get 'wkonboarding/checklists/new', :to => 'wkonboarding#checklist_new'
get 'wkonboarding/checklists/:user_id', :to => 'wkonboarding#checklist'
post 'wkonboarding/checklists/:user_id/cancel', :to => 'wkonboarding#checklist_cancel'
get 'wkonboarding/templates', :to => 'wkonboarding#templates'
post 'wkonboarding/templates', :to => 'wkonboarding#save_template'
delete 'wkonboarding/templates/:id', :to => 'wkonboarding#destroy_template'

# Holiday calendars & categories
get 'wkpublicholiday/calendars', :to => 'wkpublicholiday#calendars'
post 'wkpublicholiday/calendars', :to => 'wkpublicholiday#calendar_save'
delete 'wkpublicholiday/calendars/:id', :to => 'wkpublicholiday#calendar_destroy'
get 'wkpublicholiday/categories', :to => 'wkpublicholiday#categories'
post 'wkpublicholiday/categories', :to => 'wkpublicholiday#category_save'
delete 'wkpublicholiday/categories/:id', :to => 'wkpublicholiday#category_destroy'


# HR documents
get 'wkhrdocument', :to => 'wkhrdocument#index'
get 'wkhrdocument/new', :to => 'wkhrdocument#new'
get 'wkhrdocument/categories', :to => 'wkhrdocument#categories'
post 'wkhrdocument/categories', :to => 'wkhrdocument#category_save'
delete 'wkhrdocument/categories/:id', :to => 'wkhrdocument#category_destroy'
get 'wkhrdocument/:id/edit', :to => 'wkhrdocument#edit'
post 'wkhrdocument/save', :to => 'wkhrdocument#save'
delete 'wkhrdocument/:id', :to => 'wkhrdocument#destroy'

# Expense administration
get 'wkexpenseadmin', :to => 'wkexpenseadmin#index'
get 'wkexpenseadmin/categories', :to => 'wkexpenseadmin#categories'
post 'wkexpenseadmin/categories', :to => 'wkexpenseadmin#category_save'
delete 'wkexpenseadmin/categories/:id', :to => 'wkexpenseadmin#category_destroy'
get 'wkexpenseadmin/policies', :to => 'wkexpenseadmin#policies'
post 'wkexpenseadmin/policies', :to => 'wkexpenseadmin#policy_save'
delete 'wkexpenseadmin/policies/:id', :to => 'wkexpenseadmin#policy_destroy'
get 'wkexpenseadmin/claims', :to => 'wkexpenseadmin#claims'
post 'wkexpenseadmin/claims', :to => 'wkexpenseadmin#claim_save'
post 'wkexpenseadmin/claims/:id/payments', :to => 'wkexpenseadmin#claim_payment'
post 'wkexpenseadmin/claims/:id/cancel', :to => 'wkexpenseadmin#claim_cancel'
delete 'wkexpenseadmin/claims/:id', :to => 'wkexpenseadmin#claim_destroy'
get 'wkexpenseadmin/advances', :to => 'wkexpenseadmin#advances'
post 'wkexpenseadmin/advances', :to => 'wkexpenseadmin#advance_save'
post 'wkexpenseadmin/rates', :to => 'wkexpenseadmin#rate_save'
delete 'wkexpenseadmin/rates/:id', :to => 'wkexpenseadmin#rate_destroy'
delete 'wkexpenseadmin/advances/:id', :to => 'wkexpenseadmin#advance_destroy'
get 'wkexpenseadmin/finance', :to => 'wkexpenseadmin#finance'

# Announcements
get 'wkannouncement', :to => 'wkannouncement#index'
get 'wkannouncement/new', :to => 'wkannouncement#new'
post 'wkannouncement', :to => 'wkannouncement#create'
get 'wkannouncement/status', :to => 'wkannouncement#status'
get 'wkannouncement/:id', :to => 'wkannouncement#show'
get 'wkannouncement/:id/edit', :to => 'wkannouncement#edit'
post 'wkannouncement/:id', :to => 'wkannouncement#update'
delete 'wkannouncement/:id', :to => 'wkannouncement#destroy'
post 'wkannouncement/:id/acknowledge', :to => 'wkannouncement#acknowledge'
get 'wkannouncement/:id/acks', :to => 'wkannouncement#acks'

# Payroll identifier assignments
get 'wkpayrolladmin/employee_identifiers', :to => 'wkpayrolladmin#employee_identifiers'
get 'wkpayrolladmin/countries/new', :to => 'wkpayrolladmin#country_edit'
get 'wkpayrolladmin/countries/:id/edit', :to => 'wkpayrolladmin#country_edit'
get 'wkpayrolladmin/groups/new', :to => 'wkpayrolladmin#group_edit'
get 'wkpayrolladmin/groups/:id/edit', :to => 'wkpayrolladmin#group_edit'
post 'wkpayrolladmin/groups/:id/mappings', :to => 'wkpayrolladmin#group_mapping_save'
delete 'wkpayrolladmin/mappings/:id', :to => 'wkpayrolladmin#group_mapping_destroy'
get 'wkpayrolladmin/groups/:id', :to => 'wkpayrolladmin#group_show'
get 'wkpayrolladmin/identifiers/import', :to => 'wkpayrolladmin#identifier_import'
post 'wkpayrolladmin/identifiers/import', :to => 'wkpayrolladmin#identifier_import_save'
get 'wkpayrolladmin/identifiers/employees/:user_id', :to => 'wkpayrolladmin#employee_identifiers_detail'
get 'wkpayrolladmin/periods/:id', :to => 'wkpayrolladmin#period_show'
post 'wkpayrolladmin/periods/:id/lock', :to => 'wkpayrolladmin#period_lock'
post 'wkpayrolladmin/periods/:id/reopen', :to => 'wkpayrolladmin#period_reopen'
post 'wkpayrolladmin/periods/:id/runs', :to => 'wkpayrolladmin#period_run'
post 'wkpayrolladmin/periods/:id/export', :to => 'wkpayrolladmin#period_export'
get 'wkpayrolladmin/runs/:id', :to => 'wkpayrolladmin#run_show'
post 'wkpayrolladmin/runs/:id/verify', :to => 'wkpayrolladmin#run_verify'
post 'wkpayrolladmin/runs/:id/cancel', :to => 'wkpayrolladmin#run_cancel'
post 'wkpayrolladmin/runs/:id/adjustments', :to => 'wkpayrolladmin#run_adjustments'
post 'wkpayrolladmin/runs/:id/retro', :to => 'wkpayrolladmin#run_retro'
post 'wkpayrolladmin/runs/:id/reproduce', :to => 'wkpayrolladmin#run_reproduce'
post 'wkpayrolladmin/templates/:id/draft', :to => 'wkpayrolladmin#payslip_template_draft'
get 'wkpayrolladmin/runs/:id/employees/:employee_id', :to => 'wkpayrolladmin#run_employee'
get 'wkpayrolladmin/templates', :to => 'wkpayrolladmin#payslip_templates'
get 'wkpayrolladmin/templates/new', :to => 'wkpayrolladmin#payslip_template_new'
get 'wkpayrolladmin/templates/:id', :to => 'wkpayrolladmin#payslip_template_show'
get 'wkpayrolladmin/employee_identifiers/:user_id', :to => 'wkpayrolladmin#employee_identifiers_detail'
post 'wkpayrolladmin/employee_identifiers/:user_id', :to => 'wkpayrolladmin#assignment_save'


# Performance
get 'wkperformance', :to => 'wkperformance#index'
get 'wkperformance/cycles', :to => 'wkperformance#cycles'
get 'wkperformance/cycles/new', :to => 'wkperformance#cycle_new'
get 'wkperformance/cycles/:id', :to => 'wkperformance#cycle'
post 'wkperformance/cycles', :to => 'wkperformance#cycle_save'
post 'wkperformance/cycles/:id', :to => 'wkperformance#cycle_save'
delete 'wkperformance/cycles/:id', :to => 'wkperformance#cycle_destroy'
post 'wkperformance/review_add', :to => 'wkperformance#review_add'
get 'wkperformance/reviews', :to => 'wkperformance#reviews'
get 'wkperformance/reviews/:id', :to => 'wkperformance#review'
post 'wkperformance/reviews/:id', :to => 'wkperformance#review_save'
get 'wkperformance/goals', :to => 'wkperformance#goals'
get 'wkperformance/goals/new', :to => 'wkperformance#goal_edit'
get 'wkperformance/goals/:id', :to => 'wkperformance#goal'
get 'wkperformance/goals/:id/edit', :to => 'wkperformance#goal_edit'
post 'wkperformance/goals', :to => 'wkperformance#goal_save'
post 'wkperformance/goals/:id', :to => 'wkperformance#goal_save'
post 'wkperformance/goals/:id/checkin', :to => 'wkperformance#goal_checkin'
get 'wkperformance/templates', :to => 'wkperformance#templates'
get 'wkperformance/templates/new', :to => 'wkperformance#template_edit'
get 'wkperformance/templates/:id/edit', :to => 'wkperformance#template_edit'
post 'wkperformance/templates', :to => 'wkperformance#template_save'
post 'wkperformance/templates/:id', :to => 'wkperformance#template_save'
delete 'wkperformance/templates/:id', :to => 'wkperformance#template_destroy'
get 'wkperformance/plans', :to => 'wkperformance#plans'
post 'wkperformance/plans', :to => 'wkperformance#plan_save'
delete 'wkperformance/plans/:id', :to => 'wkperformance#plan_destroy'
get 'wkperformance/recommendations', :to => 'wkperformance#recommendations'
post 'wkperformance/recommendations', :to => 'wkperformance#recommendation_save'
delete 'wkperformance/recommendations/:id', :to => 'wkperformance#recommendation_destroy'

# Recruitment
get 'wkrecruitment', :to => 'wkrecruitment#index'
get 'wkrecruitment/requisitions', :to => 'wkrecruitment#requisitions'
get 'wkrecruitment/requisitions/new', :to => 'wkrecruitment#requisition_edit'
get 'wkrecruitment/requisitions/:id', :to => 'wkrecruitment#requisition'
get 'wkrecruitment/requisitions/:id/edit', :to => 'wkrecruitment#requisition_edit'
post 'wkrecruitment/requisitions', :to => 'wkrecruitment#requisition_save'
post 'wkrecruitment/requisitions/:id', :to => 'wkrecruitment#requisition_save'
delete 'wkrecruitment/requisitions/:id', :to => 'wkrecruitment#requisition_destroy'
get 'wkrecruitment/candidates', :to => 'wkrecruitment#candidates'
get 'wkrecruitment/candidates/new', :to => 'wkrecruitment#candidate_edit'
get 'wkrecruitment/candidates/:id/edit', :to => 'wkrecruitment#candidate_edit'
post 'wkrecruitment/candidates', :to => 'wkrecruitment#candidate_save'
post 'wkrecruitment/candidates/:id', :to => 'wkrecruitment#candidate_save'
delete 'wkrecruitment/candidates/:id', :to => 'wkrecruitment#candidate_destroy'
post 'wkrecruitment/candidates/:id/anonymize', :to => 'wkrecruitment#candidate_anonymize'
post 'wkrecruitment/applications', :to => 'wkrecruitment#application_add'
post 'wkrecruitment/applications/:id', :to => 'wkrecruitment#application_update'
post 'wkrecruitment/applications/:id/move', :to => 'wkrecruitment#application_move'
post 'wkrecruitment/applications/:id/reject', :to => 'wkrecruitment#application_reject'
post 'wkrecruitment/applications/:id/withdraw', :to => 'wkrecruitment#application_withdraw'
post 'wkrecruitment/applications/:id/interviews', :to => 'wkrecruitment#application_interview_save'
post 'wkrecruitment/applications/:id/offers', :to => 'wkrecruitment#application_offer_save'
post 'wkrecruitment/offers/:id/transition', :to => 'wkrecruitment#application_offer_event'
post 'wkrecruitment/requisitions/:id/close', :to => 'wkrecruitment#requisition_close'
get 'wkrecruitment/stages', :to => 'wkrecruitment#stages'
get 'wkrecruitment/interviews', :to => 'wkrecruitment#interviews'
get 'wkrecruitment/interviews/new', :to => 'wkrecruitment#interviews'
get 'wkrecruitment/interviews/:id/edit', :to => 'wkrecruitment#interviews'
post 'wkrecruitment/interviews', :to => 'wkrecruitment#interview_save'
post 'wkrecruitment/interviews/:id', :to => 'wkrecruitment#interview_save'
post 'wkrecruitment/interviews/:id/delete', :to => 'wkrecruitment#interview_destroy'
get 'wkrecruitment/jobs', :to => 'wkrecruitment#jobs'
post 'wkrecruitment/jobs/:id/post', :to => 'wkrecruitment#job_post'
post 'wkrecruitment/jobs/:id/apply', :to => 'wkrecruitment#job_apply'
post 'wkrecruitment/stages', :to => 'wkrecruitment#stage_save'
delete 'wkrecruitment/stages/:id', :to => 'wkrecruitment#stage_destroy'
get 'wkrecruitment/approvals', :to => 'wkrecruitment#approvals'
post 'wkrecruitment/approvals/:id', :to => 'wkrecruitment#approval_decide'

# Compensation
get 'wkcompensation', :to => 'wkcompensation#index'
get 'wkcompensation/components', :to => 'wkcompensation#components'
post 'wkcompensation/components/load_examples', :to => 'wkcompensation#load_example_components'
get 'wkcompensation/components/new', :to => 'wkcompensation#component_edit'
get 'wkcompensation/components/:id/edit', :to => 'wkcompensation#component_edit'
post 'wkcompensation/components', :to => 'wkcompensation#component_save'
post 'wkcompensation/components/:id', :to => 'wkcompensation#component_save'
delete 'wkcompensation/components/:id', :to => 'wkcompensation#component_destroy'
get 'wkcompensation/structures', :to => 'wkcompensation#structures'
get 'wkcompensation/structures/new', :to => 'wkcompensation#structure_edit'
get 'wkcompensation/structures/:id/edit', :to => 'wkcompensation#structure_edit'
post 'wkcompensation/structures', :to => 'wkcompensation#structure_save'
post 'wkcompensation/structures/:id', :to => 'wkcompensation#structure_save'
delete 'wkcompensation/structures/:id', :to => 'wkcompensation#structure_destroy'
get 'wkcompensation/employees', :to => 'wkcompensation#employees'
get 'wkcompensation/employees/:employee_id', :to => 'wkcompensation#employee_revisions'
post 'wkcompensation/employees/:employee_id', :to => 'wkcompensation#revision_save'
get 'wkcompensation/revisions', :to => 'wkcompensation#revisions'
post 'wkcompensation/revisions/:id', :to => 'wkcompensation#revision_decide'

# Workforce
get 'wkworkforce', :to => 'wkworkforce#index'
get 'wkworkforce/allocations', :to => 'wkworkforce#allocations'
get 'wkworkforce/allocations/new', :to => 'wkworkforce#allocation_edit'
get 'wkworkforce/allocations/:id/edit', :to => 'wkworkforce#allocation_edit'
post 'wkworkforce/allocations', :to => 'wkworkforce#allocation_save'
post 'wkworkforce/allocations/:id', :to => 'wkworkforce#allocation_save'
delete 'wkworkforce/allocations/:id', :to => 'wkworkforce#allocation_destroy'
get 'wkworkforce/availability', :to => 'wkworkforce#availability'
get 'wkworkforce/conflicts', :to => 'wkworkforce#conflicts'
post 'wkworkforce/conflicts/check', :to => 'wkworkforce#conflicts_check'
get 'wkworkforce/planning', :to => 'wkworkforce#planning'
get 'wkworkforce/workload', :to => 'wkworkforce#workload'
get 'wkworkforce/departments', :to => 'wkworkforce#departments'
get 'wkworkforce/projects', :to => 'wkworkforce#projects'
get 'wkworkforce/recommend', :to => 'wkworkforce#recommend'
get 'wkworkforce/settings', :to => 'wkworkforce#settings'
post 'wkworkforce/settings', :to => 'wkworkforce#settings_save'
get 'wkworkforce/timesheets', :to => 'wkworkforce#timesheets'


# HR reports (wave 5)
get 'wkhrreport', :to => 'wkhrreport#index'
get 'wkhrreport/export/:slug', :to => 'wkhrreport#export'
get 'wkhrreport/:slug', :to => 'wkhrreport#show'

# HR imports (wave 5)
get 'wkhrimport', :to => 'wkhrimport#index'
get 'wkaudit', :to => 'wkaudit#index'
get 'wkdashboard/executive', :to => 'wkdashboard#executive'
get 'wkdashboard/finance', :to => 'wkdashboard#finance'
get 'wkdashboard/hr_admin', :to => 'wkdashboard#hr_admin'
get 'wkdashboard/hr_operations', :to => 'wkdashboard#hr_operations'
get 'wkdashboard/manager', :to => 'wkdashboard#manager'
get 'wkdashboard/my_dashboard', :to => 'wkdashboard#my_dashboard'
get 'wkdashboard/home', :to => 'wkdashboard#home'
get 'wkdashboard/workforce', :to => 'wkdashboard#workforce'
get 'wkdashboard/performance', :to => 'wkdashboard#performance'
get 'wkdashboard/recruitment', :to => 'wkdashboard#recruitment'
get 'wkdashboard/widgets/:dashboard/:widget', :to => 'wkdashboard#widget'
get 'wkdashboard/widgets/:dashboard/:widget/export', :to => 'wkdashboard#widget_export'
get 'wkdashboard/admin', :to => 'wkdashboard#dashboard_admin'
post 'wkdashboard/admin', :to => 'wkdashboard#dashboard_admin_save'
post 'wkdashboard/layout', :to => 'wkdashboard#layout_save'
post 'wkdashboard/layout/reset', :to => 'wkdashboard#layout_reset'
post 'wkdashboard/layout/toggle', :to => 'wkdashboard#layout_toggle'
post 'wkdashboard/filters', :to => 'wkdashboard#filters_save'
get 'wkbranding', :to => 'wkbranding#index'
post 'wkbranding/save', :to => 'wkbranding#save'
get 'wkbranding/logo', :to => 'wkbranding#logo'
get 'wkaccess', :to => 'wkaccess#index'
get 'wkwebhooks', :to => 'wkwebhooks#index'
get 'wkwebhooks/new', :to => 'wkwebhooks#new'
get 'wkwebhooks/:id/edit', :to => 'wkwebhooks#edit'
post 'wkwebhooks/:id', :to => 'wkwebhooks#save'
post 'wkwebhooks', :to => 'wkwebhooks#save'
delete 'wkwebhooks/:id', :to => 'wkwebhooks#destroy'
get 'wkaccess/roles/new', :to => 'wkaccess#role_new'
get 'wkaccess/roles/:id/edit', :to => 'wkaccess#role_edit'
post 'wkaccess/roles', :to => 'wkaccess#role_save'
delete 'wkaccess/roles/:id', :to => 'wkaccess#role_destroy'
post 'wkaccess/assignments', :to => 'wkaccess#assignment_save'
delete 'wkaccess/assignments/:id', :to => 'wkaccess#assignment_destroy'
get 'wkhrimport/:slug', :to => 'wkhrimport#show'
get 'wkhrimport/:slug/template', :to => 'wkhrimport#template'
post 'wkhrimport/:slug/upload', :to => 'wkhrimport#upload'
post 'wkhrimport/:slug/confirm', :to => 'wkhrimport#confirm'


# Employee qualifications (phase 1)
get 'wkqualifications', :to => 'wkqualification#index'
post 'wkqualifications', :to => 'wkqualification#save'
delete 'wkqualifications/:id', :to => 'wkqualification#destroy'

# Employment change history (phase 1)
get 'wkemploymentchanges', :to => 'wkemploymentchange#index'
post 'wkemploymentchanges', :to => 'wkemploymentchange#save'
delete 'wkemploymentchanges/:id', :to => 'wkemploymentchange#destroy'

# Holiday assignments, overrides, selections and employee working weeks (phase 1)
get 'wkholidayadmin/assignments', :to => 'wkholidayadmin#assignments'
post 'wkholidayadmin/assignments', :to => 'wkholidayadmin#assignment_save'
delete 'wkholidayadmin/assignments/:id', :to => 'wkholidayadmin#assignment_destroy'
get 'wkholidayadmin/overrides', :to => 'wkholidayadmin#overrides'
post 'wkholidayadmin/overrides', :to => 'wkholidayadmin#override_save'
delete 'wkholidayadmin/overrides/:id', :to => 'wkholidayadmin#override_destroy'
get 'wkholidayadmin/selections', :to => 'wkholidayadmin#selections'
post 'wkholidayadmin/selections', :to => 'wkholidayadmin#selection_save'
delete 'wkholidayadmin/selections/:id', :to => 'wkholidayadmin#selection_destroy'
get 'wkholidayadmin/work_calendars', :to => 'wkholidayadmin#work_calendars'
post 'wkholidayadmin/work_calendars', :to => 'wkholidayadmin#work_calendar_save'
delete 'wkholidayadmin/work_calendars/:id', :to => 'wkholidayadmin#work_calendar_destroy'
get 'wkholidayadmin', :to => 'wkholidayadmin#index'
get 'wkholidayadmin/groups', :to => 'wkholidayadmin#groups'
get 'wkholidayadmin/groups/new', :to => 'wkholidayadmin#group_new'
get 'wkholidayadmin/groups/:id/edit', :to => 'wkholidayadmin#group_edit'
post 'wkholidayadmin/groups', :to => 'wkholidayadmin#group_save'
delete 'wkholidayadmin/groups/:id', :to => 'wkholidayadmin#group_destroy'
post 'wkholidayadmin/group_members', :to => 'wkholidayadmin#member_save'
delete 'wkholidayadmin/group_members/:id', :to => 'wkholidayadmin#member_destroy'
get 'wkholidayadmin/approvals', :to => 'wkholidayadmin#approvals'
post 'wkholidayadmin/approvals/:id/decide', :to => 'wkholidayadmin#approval_decide'
get 'wkholidayadmin/changes', :to => 'wkholidayadmin#changes'
get 'wkholidayadmin/recalculations', :to => 'wkholidayadmin#recalculations'
post 'wkholidayadmin/recalculations/:id/decide', :to => 'wkholidayadmin#recalculation_decide'
get 'wkholidayadmin/employees', :to => 'wkholidayadmin#employees'
get 'wkholidayadmin/employees/:user_id', :to => 'wkholidayadmin#employee_settings'
get 'wkholidayadmin/holidays', :to => 'wkholidayadmin#holidays'
get 'wkholidayadmin/calendars', :to => 'wkpublicholiday#calendars'
get 'wkholidayadmin/calendars/new', :to => 'wkpublicholiday#calendar_new'
get 'wkholidayadmin/calendars/:id', :to => 'wkpublicholiday#calendar_show'
get 'wkholidayadmin/calendars/:id/edit', :to => 'wkpublicholiday#calendar_edit'
get 'wkholidayadmin/calendars/:id/holidays/new', :to => 'wkholidayadmin#holiday_new'
get 'wkholidayadmin/categories', :to => 'wkpublicholiday#categories'
get 'wkholidayadmin/categories/new', :to => 'wkpublicholiday#category_new'
get 'wkholidayadmin/categories/:id/edit', :to => 'wkpublicholiday#category_edit'
get 'wkholidayadmin/groups/:id', :to => 'wkholidayadmin#group_show'
get 'wkholidayadmin/import', :to => 'wkholidayadmin#import'
get 'wkholidayadmin/export', :to => 'wkholidayadmin#export', :defaults => { :format => 'csv' }
get 'wkholidayadmin/occurrences/:id', :to => 'wkholidayadmin#occurrence'
get 'wkholidayadmin/holidays/:id', :to => 'wkholidayadmin#holiday_detail'

# Mandatory training rules (phase 1)
get 'wktraining/requirements', :to => 'wktraining#requirements'
post 'wktraining/requirements', :to => 'wktraining#requirement_save'
delete 'wktraining/requirements/:id', :to => 'wktraining#requirement_destroy'


# My attendance and correction requests (phase 2)
get 'wkmyattendance', :to => 'wkmyattendance#index'
post 'wkmyattendance/punch', :to => 'wkmyattendance#punch_create'
post 'wkmyattendance/clock_in', :to => 'wkmyattendance#clock_in'
post 'wkmyattendance/clock_out', :to => 'wkmyattendance#clock_out'
get 'wkmyattendance/corrections', :to => 'wkmyattendance#corrections'
get 'wkattendance/requests', :to => 'wkattendancerequests#requests'
post 'wkattendance/periods/submit', :to => 'wkattendancerequests#period_submit'
post 'wkattendance/requests/:id/withdraw', :to => 'wkattendancerequests#withdraw'
get 'wkattendance/records/new', :to => 'wkattendancerequests#records_new'
post 'wkattendance/records', :to => 'wkattendancerequests#record_create'
post 'wkmyattendance/corrections', :to => 'wkmyattendance#correction_create'

# Employee assets (phase 2)
get 'wkemployeeassets', :to => 'wkemployeeasset#index'
post 'wkemployeeassets', :to => 'wkemployeeasset#save'
delete 'wkemployeeassets/:id', :to => 'wkemployeeasset#destroy'

# Training attendees and completions (phase 2)
get 'wktraining/sessions/:id/attendees', :to => 'wktraining#session_attendees'
post 'wktraining/sessions/:id/attendees', :to => 'wktraining#attendee_add'
delete 'wktraining/attendees/:id', :to => 'wktraining#attendee_destroy'
get 'wktraining/completions', :to => 'wktraining#completions'

# HR document download (phase 2)
get 'wkhrdocument/:id/download', :to => 'wkhrdocument#download'

# Claim lines (phase 2)
get 'wkexpenseadmin/claims/:id/lines', :to => 'wkexpenseadmin#claim_lines'
post 'wkexpenseadmin/claims/:report_id/lines', :to => 'wkexpenseadmin#claim_line_save'
delete 'wkexpenseadmin/claim_lines/:id', :to => 'wkexpenseadmin#claim_line_destroy'

# Recruitment job board, CV and approvals (phase 2)
get 'wkrecruitment/board', :to => 'wkrecruitment#board'
post 'wkrecruitment/board/:id/apply', :to => 'wkrecruitment#board_apply'
get 'wkrecruitment/candidates/:id/cv', :to => 'wkrecruitment#candidate_cv'

# Compensation revision apply (phase 2)
post 'wkcompensation/revisions/:id/apply', :to => 'wkcompensation#revision_apply'


# My payslips and payslip PDF (phase 3)
get 'wkmypayslip', :to => 'wkmypayslip#index'
get 'wkpayrolladmin/payslips/:id/pdf', :to => 'wkpayrolladmin#payslip_pdf'


# Payroll engine: rule packs and calculation (payroll engine phase)
get 'wkpayrolladmin/rule_packs', :to => 'wkpayrolladmin#rule_packs'
get 'wkpayrolladmin/rule_packs/new', :to => 'wkpayrolladmin#rule_pack_edit'
get 'wkpayrolladmin/rule_packs/:id/edit', :to => 'wkpayrolladmin#rule_pack_edit'
post 'wkpayrolladmin/rule_packs', :to => 'wkpayrolladmin#rule_pack_save'
post 'wkpayrolladmin/rule_packs/:id', :to => 'wkpayrolladmin#rule_pack_save'
delete 'wkpayrolladmin/rule_packs/:id', :to => 'wkpayrolladmin#rule_pack_destroy'
get 'wkpayrolladmin/payslips/:id', :to => 'wkpayrolladmin#payslip_show'
post 'wkpayrolladmin/payslips/:id/calculate', :to => 'wkpayrolladmin#payslip_calculate'
post 'wkpayrolladmin/runs/:id/calculate', :to => 'wkpayrolladmin#run_calculate'


# Manual payslip lines (rule refinements)
post 'wkpayrolladmin/payslips/:id/lines', :to => 'wkpayrolladmin#payslip_line_save'
delete 'wkpayrolladmin/payslip_lines/:id', :to => 'wkpayrolladmin#payslip_line_destroy'


# Resource planner grid (P3)
get 'wkplanner', :to => 'wkplanner#index'
get 'wkplanner/capacity', :to => 'wkplanner#capacity'
get 'wkplanner/forecast', :to => 'wkplanner#forecast'
get 'wkplanner/balancing', :to => 'wkplanner#balancing'
post 'wkplanner/balancing/apply', :to => 'wkplanner#balancing_apply'
get 'wkplanner/dashboard', :to => 'wkplanner#dashboard'
get 'wkplanner/dashboards', :to => 'wkplanner#dashboard'
# The Resource Planner instance of the scrap serves the same screens on these URLs.
get 'resource_planner', :to => 'wkplanner#index'
get 'resource_planner/capacity', :to => 'wkplanner#capacity'
get 'resource_planner/forecast', :to => 'wkplanner#forecast'
get 'resource_planner/balancing', :to => 'wkplanner#balancing'
get 'resource_planner/dashboards', :to => 'wkplanner#dashboard'
get 'resource_planner/leave', :to => 'wkleaverequest#my_leave'
get 'resource_planner/leave/approvals', :to => 'wkleaverequest#approvals'
get 'resource_planner/leave/new', :to => 'wkleaverequest#edit'
post 'wkplanner/dashboard/widgets', :to => 'wkplanner#widget_add'
post 'wkplanner/dashboard/widgets/:key/move', :to => 'wkplanner#widget_move'
delete 'wkplanner/dashboard/widgets/:key', :to => 'wkplanner#widget_remove'
post 'wkplanner/bookings', :to => 'wkplanner#booking_save'
post 'wkplanner/bookings/:id', :to => 'wkplanner#booking_save'
delete 'wkplanner/bookings/:id', :to => 'wkplanner#booking_destroy'

get 'wkleaveadmin', :to => 'wkleaveadmin#index'
get 'wkleaveadmin/types', :to => 'wkleaveadmin#types'
get 'wkleaveadmin/types/new', :to => 'wkleaveadmin#type_edit'
get 'wkleaveadmin/types/:id/edit', :to => 'wkleaveadmin#type_edit'
post 'wkleaveadmin/types', :to => 'wkleaveadmin#type_save'
delete 'wkleaveadmin/types/:id', :to => 'wkleaveadmin#type_destroy'
get 'wkleaveadmin/policies', :to => 'wkleaveadmin#policies'
get 'wkleaveadmin/policies/new', :to => 'wkleaveadmin#policy_edit'
get 'wkleaveadmin/policies/:id/edit', :to => 'wkleaveadmin#policy_edit'
post 'wkleaveadmin/policies', :to => 'wkleaveadmin#policy_save'
delete 'wkleaveadmin/policies/:id', :to => 'wkleaveadmin#policy_destroy'
get 'wkleaveadmin/flows', :to => 'wkleaveadmin#flows'
get 'wkleaveadmin/flows/new', :to => 'wkleaveadmin#flow_edit'
get 'wkleaveadmin/flows/:id/edit', :to => 'wkleaveadmin#flow_edit'
post 'wkleaveadmin/flows', :to => 'wkleaveadmin#flow_save'
delete 'wkleaveadmin/flows/:id', :to => 'wkleaveadmin#flow_destroy'
get 'wkleaveadmin/calendars', :to => 'wkleaveadmin#calendars'
get 'wkleaveadmin/calendars/new', :to => 'wkleaveadmin#calendar_edit'
get 'wkleaveadmin/calendars/:id', :to => 'wkleaveadmin#calendar_edit', :constraints => { :id => /[0-9]+/ }
get 'wkleaveadmin/calendars/:id/edit', :to => 'wkleaveadmin#calendar_edit'
post 'wkleaveadmin/calendars', :to => 'wkleaveadmin#calendar_save'
delete 'wkleaveadmin/calendars/:id', :to => 'wkleaveadmin#calendar_destroy'
get 'wkleaveadmin/balances', :to => 'wkleaveadmin#balances'
post 'wkleaveadmin/balances/adjust', :to => 'wkleaveadmin#balance_adjust'
post 'wkleaveadmin/balances/generate', :to => 'wkleaveadmin#generate_accruals'
get 'wkleaveadmin/balances/:user_id/:leave_type_id', :to => 'wkleaveadmin#balance_detail'
get 'wkleaveadmin/balances/:id', :to => 'wkleaveadmin#balance_show', :constraints => { :id => /[0-9]+/ }
get 'wkleaverequest/calendar', :to => 'wkleaverequest#calendar'
get 'wkleaverequest/calendar_legacy', :to => 'wkleaverequest#calendar_legacy'

post 'wkleaverequest/delegations', :to => 'wkleaverequest#delegation_save'
delete 'wkleaverequest/delegations/:id', :to => 'wkleaverequest#delegation_destroy'

get 'wkleaverequest/:id/edit', :to => 'wkleaverequest#edit'
get 'wkleaverequest/:id', :to => 'wkleaverequest#show', :constraints => { :id => /[0-9]+/ }
post 'wkleaverequest/:id/cancel', :to => 'wkleaverequest#cancel'

get 'wkleaverequest/new', :to => 'wkleaverequest#new'
get 'wkleaverequest/edit', :to => 'wkleaverequest#edit'

post 'wkleaverequest/save', :to => 'wkleaverequest#save'
post 'wkleaverequest/approvals/:id/decide', :to => 'wkleaverequest#approval_decide'

get 'wkleaverequest/get_leave_available_hours', :to => 'wkleaverequest#get_leave_available_hours'

get 'wkleaverequest/get_leave_options', :to => 'wkleaverequest#get_leave_options'
get 'wkleaverequest/:id', :to => 'wkleaverequest#show'

#For HR payroll

get 'wkpayroll', :to => 'wkpayroll#index'

get 'wkpayroll/edit', :to => 'wkpayroll#edit'

post 'wkpayroll/update_user_salary', :to => 'wkpayroll#update_user_salary'

get 'wkpayroll/user_salary_settings', :to => 'wkpayroll#user_salary_settings'

get 'wkpayroll/get_group_members', :to => 'wkpayroll#get_group_members'

get 'wkpayroll/get_membersby_group', :to => 'wkpayroll#get_membersby_group'

get 'wkpayroll/usrsettingsindex', :to => 'wkpayroll#usrsettingsindex'

match 'wkpayroll/payrollsettings', :to => 'wkpayroll#payrollsettings', :via => [:get, :post]

post 'wkpayroll/save_bulk_edit', :to => 'wkpayroll#save_bulk_edit'

get 'wkpayroll/export', :to => 'wkpayroll#export'

get 'wkpayroll/income_tax', :to => 'wkpayroll#income_tax'

post 'wkpayroll/income_tax', :to => 'wkpayroll#income_tax'

get 'wkpayroll/get_recursive_comp', :to => 'wkpayroll#get_recursive_comp'

delete 'wkpayroll/destroy', to: 'wkpayroll#destroy'
post 'wkbase/ui_mode', to: 'wkbase#ui_mode'

# For HR Scheduling

get 'wkscheduling', :to => 'wkscheduling#index'

get 'wkscheduling/edit', :to => 'wkscheduling#edit'

post 'wkscheduling/update', :to => 'wkscheduling#update'

# For HR Scheduling Shift

get 'wkshift', :to => 'wkshift#index'

get 'wkshift/edit', :to => 'wkshift#edit'

get 'wkshift/:id/edit', :to => 'wkshift#edit'

get 'wkshift/update', :to => 'wkshift#update'

post 'wkshift/shift_role_update', :to => 'wkshift#shift_role_update'

# For HR Skills

get 'wkskill', :to => 'wkskill#index'

get 'projects/:project_id/wkskill', :to => 'wkskill#index'

get 'wkskill/edit', :to => 'wkskill#edit'

get 'wkskill/:id/edit', :to => 'wkskill#edit'

post 'wkskill/save', :to => 'wkskill#save'

delete 'wkskill/:id', :to => 'wkskill#destroy'

# For HR Referrals

get 'wkreferrals', to: 'wkreferrals#index'

get 'wkreferrals/edit', to: 'wkreferrals#edit'

get 'wkreferrals/:id/edit', to: 'wkreferrals#edit'

post 'wkreferrals/update', to: 'wkreferrals#update'

delete 'wkreferrals/:id', to: 'wkreferrals#destroy'

get 'wkreferrals/convert', to: 'wkreferrals#convert'

get 'wkreferrals/get_emp_details', to: 'wkreferrals#get_emp_details'

# For HR Employee

get 'wkuser', :to => 'wkuser#index'
get 'wkuser/directory', :to => 'wkuser#directory'
delete 'wkuser/:id/delete', :to => 'wkuser#destroy'
post 'wkuser/directory/views', :to => 'wkuser#directory_view_save'
get 'wkuser/new', :to => 'wkuser#employee_new'
post 'wkuser/create', :to => 'wkuser#employee_create'
get 'wkuser/org_chart', :to => 'wkuser#org_chart'
get 'wkuser/organization', :to => 'wkuser#organization'
get 'wkuser/profile', :to => 'wkuser#profile'

# Old URLs kept working — they now serve the real pages directly (no redirect)
get 'wkuser/training', :to => 'wktraining#index'
get 'wkuser/onboarding', :to => 'wkonboarding#index'

get 'wkuser/org_enum_save', :to => 'wkuser#org_enum_save'
post 'wkuser/org_enum_save', :to => 'wkuser#org_enum_save'
delete 'wkuser/org_enum_destroy', :to => 'wkuser#org_enum_destroy'

# Training & Certifications
get 'wktraining', :to => 'wktraining#index'
post 'wktraining/save_course', :to => 'wktraining#save_course'
delete 'wktraining/destroy_course', :to => 'wktraining#destroy_course'
post 'wktraining/assign', :to => 'wktraining#assign'
post 'wktraining/update_assignment', :to => 'wktraining#update_assignment'
delete 'wktraining/destroy_assignment', :to => 'wktraining#destroy_assignment'

# Onboarding
get 'wkonboarding', :to => 'wkonboarding#index'
post 'wkonboarding/save', :to => 'wkonboarding#save'
post 'wkonboarding/toggle', :to => 'wkonboarding#toggle'
delete 'wkonboarding/destroy', :to => 'wkonboarding#destroy'
post 'wkonboarding/seed_template', :to => 'wkonboarding#seed_template'

get 'wkuser/:id/edit', :to => 'wkuser#edit'

get 'wkuser/:id/employment', :to => 'wkuser#employment'
post 'wkuser/:id/employment', :to => 'wkuser#employment_save'
post 'wkuser/:id/terminate', :to => 'wkuser#terminate'
get 'wkuser/:id/rehire', :to => 'wkuser#rehire'
post 'wkuser/:id/rehire', :to => 'wkuser#rehire_save'
get 'wkuser/:id/export', :to => 'wkuser#export'

post 'wkuser/:id/save', :to => 'wkuser#save'
patch 'wkuser/:id/save', :to => 'wkuser#save'

post 'wkuser/:id/assets', :to => 'wkuser#asset_assign'
get 'wkuser/:id', :to => 'wkuser#show'

#For CRM Lead

get 'wklead', :to => 'wklead#index'

# get 'wklead/:id', :to => 'wklead#show'

get 'wklead/:id/edit', :to => 'wklead#edit'

get 'wklead/edit', :to => 'wklead#edit'

post 'wklead/update', :to => 'wklead#update'

get 'wklead/covert', :to => 'wklead#convert'

delete 'wklead/:id', :to => 'wklead#destroy'

# For CRM Account

get 'wkcrmaccount', :to => 'wkcrmaccount#index'

post 'wkcrmaccount/update', :to => 'wkcrmaccount#update'

get 'wkcrmaccount/:id/edit', :to => 'wkcrmaccount#edit'

get 'wkcrmaccount/edit', :to => 'wkcrmaccount#edit'

delete 'wkcrmaccount/:id', :to => 'wkcrmaccount#destroy'

# For CRM Opportunity

get 'wkopportunity', :to => 'wkopportunity#index'

get 'wkopportunity/edit', :to => 'wkopportunity#edit'

get 'wkopportunity/:id/edit', :to => 'wkopportunity#edit'

get 'wkopportunity/update', :to => 'wkopportunity#update'

delete 'wkopportunity/:id', :to => 'wkopportunity#destroy'

# CRM notes, contact links, saved filters, duplicates
post 'wkcrmnotes', :to => 'wkcrmnotes#create'
delete 'wkcrmnotes/:id', :to => 'wkcrmnotes#destroy'

post 'wkcrmcontactissues', :to => 'wkcrmcontactissues#create'
delete 'wkcrmcontactissues/:id', :to => 'wkcrmcontactissues#destroy'

post 'wkcrmqueries', :to => 'wkcrmqueries#create'
get 'wkcrmqueries/:id/apply', :to => 'wkcrmqueries#apply'
delete 'wkcrmqueries/:id', :to => 'wkcrmqueries#destroy'

get 'wkcrmduplicates', :to => 'wkcrmduplicates#index'
post 'wkcrmduplicates/merge', :to => 'wkcrmduplicates#merge'

post 'wkcrmbulk', :to => 'wkcrmbulk#update'
get 'wkcrmreminders', :to => 'wkcrmreminders#index'
post 'wkcrmreminders/:id/done', :to => 'wkcrmreminders#done'
get 'wkcrmimport', :to => 'wkcrmimport#index'
post 'wkcrmimport', :to => 'wkcrmimport#create'

get 'wkcrmtags', :to => 'wkcrmtags#index'
post 'wkcrmtags', :to => 'wkcrmtags#create'
delete 'wkcrmtags/:id', :to => 'wkcrmtags#destroy'
post 'wkcrmphotos', :to => 'wkcrmphotos#create'
get 'wkcrmphotos/:id', :to => 'wkcrmphotos#show'
delete 'wkcrmphotos/:id', :to => 'wkcrmphotos#destroy'
get 'wkcrmrecentviews', :to => 'wkcrmrecentviews#index'
get 'wkcrmprojectsettings', :to => 'wkcrmprojectsettings#index'
post 'wkcrmprojectsettings', :to => 'wkcrmprojectsettings#update'

# For CRM

get 'wkcrmactivity', :to => 'wkcrmactivity#index'

get 'wkcrmactivity/:id/edit', :to => 'wkcrmactivity#edit'

get 'wkcrmactivity/edit', :to => 'wkcrmactivity#edit'

post 'wkcrmactivity/update', :to => 'wkcrmactivity#update'

delete 'wkcrmactivity/:id', :to => 'wkcrmactivity#destroy'

# For CRM Contact

get 'wkcrmcontact', :to => 'wkcrmcontact#index'

get 'wkcrmcontact/vcard', :to => 'wkcrmcontact#vcard'

get 'wkcrmcontact/edit', :to => 'wkcrmcontact#edit'

get 'wkcrmcontact/:id/edit', :to => 'wkcrmcontact#edit'

post 'wkcrmcontact/update', :to => 'wkcrmcontact#update'

delete 'wkcrmcontact/:id', :to => 'wkcrmcontact#destroy'

# For CRM Account Project

resources :projects do
	resource :wkaccountproject, :only => [], :controller => :wkaccountproject do
		get :index
	end
end

get 'wkaccountproject/edit', :to => 'wkaccountproject#edit'

get 'wkaccountproject/:id/edit', :to => 'wkaccountproject#edit'

delete 'wkaccountproject/:id', :to => 'wkaccountproject#destroy'

post 'wkaccountproject/update', :to => 'wkaccountproject#update'


# CRM

get 'wkcrm/get_act_related_ids', :to => 'wkcrm#get_act_related_ids'

get 'wkcrm/get_crm_users', to: 'wkcrm#get_crm_users'


# For CRM Sales Quote

get 'wksalesquote', :to => 'wksalesquote#index'

get 'wksalesquote/new', :to => 'wksalesquote#new'

get 'wksalesquote/edit', :to => 'wksalesquote#edit'

get 'wksalesquote/:id/edit', :to => 'wksalesquote#edit'

post 'wksalesquote/update', :to => 'wksalesquote#update'

delete 'wksalesquote/:id', :to => 'wksalesquote#destroy'

get 'wksalesquote/invreport', :to => 'wksalesquote#invreport'

get 'wksalesquote/export', :to => 'wksalesquote#export'

# For Billing Invoice

get 'wkinvoice', :to => 'wkinvoice#index'

get 'wkinvoice/new', :to => 'wkinvoice#new'

get 'wkinvoice/edit', :to => 'wkinvoice#edit'

get 'wkinvoice/:id/edit', :to => 'wkinvoice#edit'

post 'wkinvoice/update', :to => 'wkinvoice#update'

delete 'wkinvoice/:id', :to => 'wkinvoice#destroy'

get 'wkinvoice/get_account_proj_ids', :to => 'wkinvoice#get_account_proj_ids'

get 'wkinvoice/get_quantity_details', to: 'wkinvoice#get_quantity_details'

get 'wkinvoice/get_unbilled_qty_details', to: 'wkinvoice#get_unbilled_qty_details'

get 'wkinvoice/generate_time_entries', to: 'wkinvoice#generate_time_entries'

get 'wkinvoice/invoice_components', to: 'wkinvoice#invoice_components'

post 'wkinvoice/save_invoice_components', to: 'wkinvoice#save_invoice_components'

get 'wkinvoice/invreport', :to => 'wkinvoice#invreport'

get 'wkinvoice/get_inv_proj', :to => 'wkinvoice#get_inv_proj'

get 'wkinvoice/export', :to => 'wkinvoice#export'

get 'wkinvoice/calendar', :to => 'wkinvoice#calendar'

get 'wkorderentity/get_product_tax', to: 'wkorderentity#get_product_tax'

get 'wkorderentity/get_project_tax', to: 'wkorderentity#get_project_tax'

get 'wkinvoice/get_issue_dd', to: 'wkinvoice#get_issue_dd'

get 'wksalesquote/get_issue_dd', to: 'wksalesquote#get_issue_dd'

get 'wkquote/get_issue_dd', to: 'wkquote#get_issue_dd'

get 'wkpurchaseorder/get_issue_dd', to: 'wkpurchaseorder#get_issue_dd'

get 'wksupplierinvoice/get_issue_dd', to: 'wksupplierinvoice#get_issue_dd'

get 'wkorderentity/check_qty', to: 'wkorderentity#check_qty'

get 'wkorderentity/get_inv_detals', to: 'wkorderentity#get_inv_detals'

# For Billing Payment

get 'wkpayment', :to => 'wkpayment#index'

get 'wkpayment/edit', :to => 'wkpayment#edit'

get 'wkpayment/:id/edit', :to => 'wkpayment#edit'

post 'wkpayment/update', :to => 'wkpayment#update'

delete 'wkpayment/:id', to: 'wkpayment#destroy'

get 'wkpaymententity/get_billable_proj_ids', :to => 'wkpaymententity#get_billable_proj_ids'

get 'wkpaymententity/show_invoices', :to => 'wkpaymententity#show_invoices'

# For Billing Contracts

get 'wkcontract', :to => 'wkcontract#index'

get 'wkcontract/edit', :to => 'wkcontract#edit'

get 'wkcontract/:id/edit', :to => 'wkcontract#edit'

post 'wkcontract/update', :to => 'wkcontract#update'

delete 'wkcontract/:id', :to => 'wkcontract#destroy'

# For Accounting Transaction

get 'wkgltransaction', :to => 'wkgltransaction#index'

get 'wkgltransaction/edit', :to => 'wkgltransaction#edit'

get 'wkgltransaction/:id/edit', :to => 'wkgltransaction#edit'

get 'wkgltransaction/update', :to => 'wkgltransaction#update'

delete 'wkgltransaction/:id', :to => 'wkgltransaction#destroy'

get 'wkgltransaction/graph', to: 'wkgltransaction#graph'

post 'wkgltransaction/update', to: 'wkgltransaction#update'

get 'wkgltransaction/export', :to => 'wkgltransaction#export'

get 'wkgltransaction/export_templates', :to => 'wkgltransaction#export_templates'

# For Accounting Ledger

get 'wkledger', :to => 'wkledger#index'

get 'wkledger/edit', :to => 'wkledger#edit'

get 'wkledger/:id/edit', :to => 'wkledger#edit'

get 'wkledger/update', :to => 'wkledger#update'

delete 'wkledger/:id', :to => 'wkledger#destroy'

# For Purchasing RFQ

get 'wkrfq', :to => 'wkrfq#index'

post 'wkrfq/index', :to => 'wkrfq#index'

get 'wkrfq/edit', :to => 'wkrfq#edit'

get 'wkrfq/:id/edit', :to => 'wkrfq#edit'

post 'wkrfq/update', :to => 'wkrfq#update'

delete 'wkrfq/:id', :to => 'wkrfq#destroy'

# For Purchasing Quote

get 'wkquote', :to => 'wkquote#index'

get 'wkquote/new', :to => 'wkquote#new'

get 'wkquote/edit', :to => 'wkquote#edit'

get 'wkquote/:id/edit', :to => 'wkquote#edit'

post 'wkquote/update', :to => 'wkquote#update'

delete 'wkquote/:id', :to => 'wkquote#destroy'

get 'wkquote/invreport', :to => 'wkquote#invreport'

get 'wkquote/export', :to => 'wkquote#export'

# For Purchasing Purchase Order

get 'wkpurchaseorder', :to => 'wkpurchaseorder#index'

get 'wkpurchaseorder/new', :to => 'wkpurchaseorder#new'

get 'wkpurchaseorder/edit', :to => 'wkpurchaseorder#edit'

get 'wkpurchaseorder/:id/edit', :to => 'wkpurchaseorder#edit'

post 'wkpurchaseorder/update', :to => 'wkpurchaseorder#update'

delete 'wkpurchaseorder/:id', :to => 'wkpurchaseorder#destroy'

get 'wkpurchaseorder/invreport', :to => 'wkpurchaseorder#invreport'

get 'wkpurchaseorder/get_rfq_quote_ids', :to => 'wkpurchaseorder#get_rfq_quote_ids'

get 'wkpurchaseorder/export', :to => 'wkpurchaseorder#export'

# For Purchasing Supplier Invoice

get 'wksupplierinvoice', :to => 'wksupplierinvoice#index'

get 'wksupplierinvoice/new', :to => 'wksupplierinvoice#new'

get 'wksupplierinvoice/edit', :to => 'wksupplierinvoice#edit'

get 'wksupplierinvoice/:id/edit', :to => 'wksupplierinvoice#edit'

post 'wksupplierinvoice/update', :to => 'wksupplierinvoice#update'

delete 'wksupplierinvoice/:id', :to => 'wksupplierinvoice#destroy'

get 'wksupplierinvoice/invreport', :to => 'wksupplierinvoice#invreport'

get 'wksupplierinvoice/get_rfq_po_ids', :to => 'wksupplierinvoice#get_rfq_po_ids'

get 'wksupplierinvoice/export', :to => 'wksupplierinvoice#export'

# For Purchasing Supplier Payment

get 'wksupplierpayment', :to => 'wksupplierpayment#index'

get 'wksupplierpayment/edit', :to => 'wksupplierpayment#edit'

get 'wksupplierpayment/:id/edit', :to => 'wksupplierpayment#edit'

post 'wksupplierpayment/update', :to => 'wksupplierpayment#update'

delete 'wksupplierpayment/:id', to: 'wksupplierpayment#destroy'

# For Purchasing Supplier Account

get 'wksupplieraccount', :to => 'wksupplieraccount#index'

get 'wksupplieraccount/edit', :to => 'wksupplieraccount#edit'

get 'wksupplieraccount/:id/edit', :to => 'wksupplieraccount#edit'

post 'wksupplieraccount/update', :to => 'wksupplieraccount#update'

delete 'wksupplieraccount/:id', :to => 'wksupplieraccount#destroy'

# For Purchasing Supplier Contact

get 'wksuppliercontact', :to => 'wksuppliercontact#index'

get 'wksuppliercontact/edit', :to => 'wksuppliercontact#edit'

get 'wksuppliercontact/:id/edit', :to => 'wksuppliercontact#edit'

post 'wksuppliercontact/update', :to => 'wksuppliercontact#update'

delete 'wksuppliercontact/:id', :to => 'wksuppliercontact#destroy'

# For Inventory Product

get 'wkproduct', :to => 'wkproduct#index'

post 'wkproduct/index', :to => 'wkproduct#index'

get 'wkproduct/edit', :to => 'wkproduct#edit'

get 'wkproduct/:id/edit', :to => 'wkproduct#edit'

post 'wkproduct/update', :to => 'wkproduct#update'

delete 'wkproduct/:id', :to => 'wkproduct#destroy'

get 'wkproduct/category', :to => 'wkproduct#category'

get 'wkproduct/update_category', :to => 'wkproduct#update_category'

post 'wkproduct/update_category', :to => 'wkproduct#update_category'

# For Inventory Brand

get 'wkbrand', :to => 'wkbrand#index'

post 'wkbrand/index', :to => 'wkbrand#index'

get 'wkbrand/edit', :to => 'wkbrand#edit'

get 'wkbrand/:id/edit', :to => 'wkbrand#edit'

post 'wkbrand/update', :to => 'wkbrand#update'

delete 'wkbrand/:id', :to => 'wkbrand#destroy'

get 'wkbrand/edit_product_model', :to => 'wkbrand#edit_product_model'

get 'wkbrand/:id/edit_product_model', :to => 'wkbrand#edit_product_model'

post 'wkbrand/update_product_model', :to => 'wkbrand#update_product_model'

delete 'wkbrand/:id/destroy_product_model', :to => 'wkbrand#destroy_product_model'

# For Inventory Attributes

get 'wkattributegroup', :to => 'wkattributegroup#index'

post 'wkattributegroup/index', :to => 'wkattributegroup#index'

get 'wkattributegroup/edit', :to => 'wkattributegroup#edit'

get 'wkattributegroup/:id/edit', :to => 'wkattributegroup#edit'

post 'wkattributegroup/update', :to => 'wkattributegroup#update'

delete 'wkattributegroup/:id', :to => 'wkattributegroup#destroy'

delete 'wkattributegroup/:id/destroy_product_attribute', :to => 'wkattributegroup#destroy_product_attribute'

	# For Inventory Unit of Measurement

	get 'wkunitofmeasurement', :to => 'wkunitofmeasurement#index'

	get 'wkunitofmeasurement/update', :to => 'wkunitofmeasurement#update'

# For Inventory Product Item

get 'wkproductitem', :to => 'wkproductitem#index'

post 'wkproductitem/index', :to => 'wkproductitem#index'

get 'wkproductitem/edit', :to => 'wkproductitem#edit'

get 'wkproductitem/:id/edit', :to => 'wkproductitem#edit'

post 'wkproductitem/update', :to => 'wkproductitem#update'

delete 'wkproductitem/destroy', :to => 'wkproductitem#destroy'

get 'wkproductitem/transfer', :to => 'wkproductitem#transfer'

post 'wkproductitem/update_transfer', :to => 'wkproductitem#update_transfer'

get 'wkproductitem/:id/get_material_entries', to: 'wkproductitem#get_material_entries'

get 'wkproductitem/assemble_item', :to => 'wkproductitem#assemble_item'

get 'wkproductitem/get_item_details', :to => 'wkproductitem#get_item_details'

# For Inventory Receipt

get 'wkshipment', :to => 'wkshipment#index'

get 'wkshipment/new', :to => 'wkshipment#new'

get 'wkshipment/edit', :to => 'wkshipment#edit'

get 'wkshipment/:id/edit', :to => 'wkshipment#edit'

post 'wkshipment/update', :to => 'wkshipment#update'

delete 'wkshipment/:id', :to => 'wkshipment#destroy'

get 'wkshipment/load_product_items', :to => 'wkshipment#load_product_items'

get 'wkshipment/get_supplier_invoices', :to => 'wkshipment#get_supplier_invoices'

get 'wkshipment/get_product_uom', to: 'wkshipment#get_product_uom'

get 'wkshipment/check_quantity', to: 'wkshipment#check_quantity'

# For Inventory Delivery

get 'wkdelivery', to: 'wkdelivery#index'

get 'wkdelivery/edit', to: 'wkdelivery#edit'

get 'wkdelivery/:id/edit', to: 'wkdelivery#edit'

post 'wkdelivery/update', to: 'wkdelivery#update'

delete 'wkdelivery/:id', to: 'wkdelivery#destroy'

get 'wkdelivery/load_product_items', to: 'wkdelivery#load_product_items'

get 'wkdelivery/delivery_slip', to: 'wkdelivery#delivery_slip'

get 'wkdelivery/get_invoice_no', to: 'wkdelivery#get_invoice_no'

# For Inventory Assets

get 'wkasset', :to => 'wkasset#index'

post 'wkasset/index', :to => 'wkasset#index'

get 'wkasset/edit', :to => 'wkasset#edit'

get 'wkasset/:id/edit', :to => 'wkasset#edit'

post 'wkasset/update', :to => 'wkasset#update'

delete 'wkasset/destroy', :to => 'wkasset#destroy'

get 'wkasset/transfer', :to => 'wkasset#transfer'

post 'wkasset/update_transfer', :to => 'wkasset#update_transfer'

get 'wkasset/dispose_asset', to: 'wkasset#dispose_asset'

post 'wkasset/update_disposed_asset', to: 'wkasset#update_disposed_asset'

get 'wkasset/get_product_asset', :to => 'wkasset#get_product_asset'

get 'wkasset/:id/get_material_entries', to: 'wkasset#get_material_entries'

# For Inventory Depreciation

get 'wkassetdepreciation', :to => 'wkassetdepreciation#index'

post 'wkassetdepreciation/index', :to => 'wkassetdepreciation#index'

get 'wkassetdepreciation/new', :to => 'wkassetdepreciation#new'

get 'wkassetdepreciation/edit', :to => 'wkassetdepreciation#edit'

get 'wkassetdepreciation/:id/edit', :to => 'wkassetdepreciation#edit'

post 'wkassetdepreciation/update', :to => 'wkassetdepreciation#update'

delete 'wkassetdepreciation/:id', :to => 'wkassetdepreciation#destroy'


# For Survey

get 'wksurvey', :to => 'wksurvey#index'

get 'wksurvey/edit', :to => 'wksurvey#edit'

get 'wksurvey/:id/edit', :to => 'wksurvey#edit'

get 'wksurvey/:id/survey_response', :to => 'wksurvey#survey_response'

get 'wksurvey/:id/survey_result', :to => 'wksurvey#survey_result'

post 'wksurvey/save_survey', :to => 'wksurvey#save_survey'

post 'wksurvey/update_survey', :to => 'wksurvey#update_survey'

get 'projects/:project_id/wksurvey', to: 'wksurvey#index'

get 'wksurvey/user_survey', to: 'wksurvey#user_survey'

get 'wksurvey/:id/survey', :to => 'wksurvey#survey'

delete 'wksurvey/:id', :to => 'wksurvey#destroy'

get 'wksurvey/graph', :to => 'wksurvey#graph'

get 'wksurvey/find_survey_for', :to => 'wksurvey#find_survey_for'

get 'wksurvey/email_user', :to => 'wksurvey#email_user'

post 'wksurvey/update_status', :to => 'wksurvey#update_status'

post 'wksurvey/close_current_response', :to => 'wksurvey#close_current_response'

get 'wksurvey/print_survey_result', :to => 'wksurvey#print_survey_result'

get 'wksurvey/print_survey', :to => 'wksurvey#print_survey'

get 'wksurvey/export', :to => 'wksurvey#export'

#For Report

get 'wkreport', :to => 'wkreport#index'

get 'wkreport/get_group_members', :to => 'wkreport#get_group_members'

get 'wkreport/get_membersby_group', :to => 'wkreport#get_membersby_group'

get 'wkreport/export', to: 'wkreport#export'

get 'wkreport/report', :to => 'wkreport#report'

get 'wkreport/get_reports', to: 'wkreport#get_reports'

get 'wkreport/get_report_data', to: 'wkreport#get_report_data'

# For Settings Enumeration

get 'wkcrmenumeration', :to => 'wkcrmenumeration#index'

get 'wkcrmenumeration/:id/edit', :to => 'wkcrmenumeration#edit'

get 'wkcrmenumeration/edit', :to => 'wkcrmenumeration#edit'

post 'wkcrmenumeration/update', :to => 'wkcrmenumeration#update'

delete 'wkcrmenumeration/:id', :to => 'wkcrmenumeration#destroy'

get 'wkcrmenumeration/get_crm_enumerations', to: 'wkcrmenumeration#get_crm_enumerations'


# For Settings Location

get 'wklocation', :to => 'wklocation#index'

get 'wklocation/edit', :to => 'wklocation#edit'

get 'wklocation/:id/edit', :to => 'wklocation#edit'

post 'wklocation/update', :to => 'wklocation#update'

delete 'wklocation/:id', :to => 'wklocation#destroy'

get 'wklocation/getlocations', to: 'wklocation#getlocations'


# For Settings Tax

get 'wktax', :to => 'wktax#index'

get 'wktax/edit', :to => 'wktax#edit'

get 'wktax/:id/edit', :to => 'wktax#edit'

post 'wktax/update', :to => 'wktax#update'

delete 'wktax/:id', :to => 'wktax#destroy'

# For Settings Exchange Rate

get 'wkexchangerate', :to => 'wkexchangerate#index'

post 'wkexchangerate/update', :to => 'wkexchangerate#update'
post 'wkexchangerate/sync_rates', :to => 'wkexchangerate#sync_rates'

# For Settings Permission

get 'wkgrouppermission', :to => 'wkgrouppermission#index'

post 'wkgrouppermission/update', :to => 'wkgrouppermission#update'

# For Settings Notifications

get 'wknotification', :to => 'wknotification#index'

post 'wknotification/update', :to => 'wknotification#update'

get 'wknotification/update_user_notification', to: 'wknotification#update_user_notification'

post 'wknotification/mark_read_notification', to: 'wknotification#mark_read_notification'

# Others Routes
# Base Controller

get 'wkbase/get_wkuser_data', to: 'wkbase#get_wkuser_data'

match 'wkbase/login', to: 'wkbase#login', via: [:get, :post]

get 'wkbase/update_wkuser_data', to: 'wkbase#update_wkuser_data'

get 'wkbase/update_wkuser_val', to: 'wkbase#update_wkuser_val'

get 'wkbase/my_account', to: 'wkbase#my_account'

get 'wkbase/get_groups', to: 'wkbase#get_groups'

post 'wkbase/update_clockinout', :to => 'wkbase#update_clockinout'

get 'wkbase/get_user_permissions', :to => 'wkbase#get_user_permissions'

post 'wkbase/save_issue_log', :to => 'wkbase#save_issue_log'

# For Documents

get 'wkdocument/new', :to => 'wkdocument#new'

post 'wkdocument/save', :to => 'wkdocument#save'

get 'wkdocument/download/:id', :to => 'wkdocument#download'

delete 'wkdocument/:id', :to => 'wkdocument#destroy'

get 'wkdocument/:id', :to => 'wkdocument#view'

get 'wkdocument/download/:id/:filename', :to => 'wkdocument#download', :id => /\d+/, :filename => /.*/, :as => 'download_location_attachment'

# Log Material

get 'wklogmaterial/index', to: 'wklogmaterial#index'

post 'wklogmaterial/create', to: 'wklogmaterial#create'

post 'wklogmaterial/update', to: 'wklogmaterial#update'

get 'wklogmaterial/load_spent_type', :to => 'wklogmaterial#load_spent_type'

get 'wklogmaterial/modify_product_dd', :to => 'wklogmaterial#modify_product_dd'

get 'attachments/:object_type/:object_id/edit', :to => 'attachments#edit_all', :as => :wk_object_attachments_edit

# For CRM Dashboard

get 'wkcrmdashboard', :to => 'wkcrmdashboard#index'

get 'wkcrmdashboard/graph', :to => 'wkcrmdashboard#graph'

get 'wkcrmdashboard/get_graphs', to: 'wkcrmdashboard#get_graphs'

get 'wkcrmdashboard/get_detail_report', to: 'wkcrmdashboard#get_detail_report'

match  'wkreferrals/:id/hired_employee', to: 'wkreferrals#hired_employee', via: [:get, :post]

# Public Payment Page (Unauthenticated)
get 'pay', to: 'wkpaymentauthenticate#index', as: 'payment'
post 'pay/send_code', to: 'wkpaymentauthenticate#send_code', as: 'payment_send_code'
get 'pay/verify', to: 'wkpaymentauthenticate#verify_page', as: 'payment_verify'
post 'pay/verify', to: 'wkpaymentauthenticate#verify'
get 'pay/invoices', to: 'wkpaymentauthenticate#invoices', as: 'payment_invoices'
post 'pay/process', to: 'wkpaymentauthenticate#process_payment', as: 'payment_process'

# CCAvenue Payment Gateway Routes
get 'wkpg_ccavenue/process_payment', to: 'wkpg_ccavenue#process_payment', as: 'wkpg_ccavenue_process_payment'
post 'wkpg_ccavenue/response_handler', to: 'wkpg_ccavenue#response_handler', as: 'wkpg_ccavenue_response_handler'
get 'wkpg_ccavenue/redirect_handler/:id', to: 'wkpg_ccavenue#redirect_handler', as: 'wkpg_ccavenue_redirect_handler'
post 'wkpg_ccavenue/redirect_handler', to: 'wkpg_ccavenue#redirect_handler'

# PayPal Payment Gateway Routes
get 'wkpg_paypal/process_payment', to: 'wkpg_paypal#process_payment', as: 'wkpg_paypal_process_payment'
get 'wkpg_paypal/response_handler', to: 'wkpg_paypal#response_handler', as: 'wkpg_paypal_response_handler'
get 'wkpg_paypal/cancel_handler', to: 'wkpg_paypal#cancel_handler', as: 'wkpg_paypal_cancel_handler'

get 'wklocation/location_tree', to: 'wklocation#location_tree'

# For Devices
resources :wkdevices, only: [:index, :update, :destroy] do
  collection do
    get :check
    post :check
  end
end

post 'wkcrm/bulk_email', to: 'wkcrm#bulk_email'

get 'wkinvoice/public/:token', to: 'wkinvoice#public_view'
# The scrap offers a separate URL for each new/edit form; our forms live on the list
# page, so these routes open that page.
get 'wkpublicholiday/calendars/new', :to => 'wkpublicholiday#calendar_new'
get 'wkpublicholiday/calendars/:id/edit', :to => 'wkpublicholiday#calendar_edit'
get 'wkpublicholiday/calendars/:id/holidays/new', :to => 'wkpublicholiday#index'
get 'wkpublicholiday/categories/new', :to => 'wkpublicholiday#category_new'
get 'wkpublicholiday/categories/:id/edit', :to => 'wkpublicholiday#category_edit'
get 'wkholidayadmin/holidays/:id/edit', :to => 'wkholidayadmin#holiday_edit'
get 'wkattendanceadmin/policies/new', :to => 'wkattendanceadmin#policies'
get 'wkattendanceadmin/policies/:id/edit', :to => 'wkattendanceadmin#policies'
get 'wkmyattendance/corrections/new', :to => 'wkmyattendance#corrections'
get 'wkuser/:id/termination/new', :to => 'wkuser#termination_new'
get 'wkexpenseadmin/categories/new', :to => 'wkexpenseadmin#category_new'
get 'wkexpenseadmin/categories/:id/edit', :to => 'wkexpenseadmin#category_edit'
get 'wkexpenseadmin/policies/new', :to => 'wkexpenseadmin#policy_new'
get 'wkexpenseadmin/policies/:id/edit', :to => 'wkexpenseadmin#policy_edit'
get 'wkexpenseadmin/advances/new', :to => 'wkexpenseadmin#advance_new'
get 'wkexpenseadmin/config/categories/new', :to => 'wkexpenseadmin#category_new'
get 'wkexpenseadmin/config/categories/:id/edit', :to => 'wkexpenseadmin#category_edit'
get 'wkexpenseadmin/config/policies/new', :to => 'wkexpenseadmin#policy_new'
get 'wkexpenseadmin/config/policies/:id/edit', :to => 'wkexpenseadmin#policy_edit'
get 'wkexpenseadmin/claims/new', :to => 'wkexpenseadmin#claim_new'
get 'wkexpenseadmin/claims/:id', :to => 'wkexpenseadmin#claim_show'
get 'wkpayrolladmin/payslip_countries/new', :to => 'wkpayrolladmin#payslip_countries'
get 'wkpayrolladmin/payslip_countries/:id/edit', :to => 'wkpayrolladmin#payslip_countries'
get 'wkpayrolladmin/payslip_templates/new', :to => 'wkpayrolladmin#payslip_templates'
get 'wkperformance/cycles/:id/edit', :to => 'wkperformance#cycle_edit'
get 'wkperformance/plans/new', :to => 'wkperformance#plan_new'
get 'wkperformance/plans/:id/edit', :to => 'wkperformance#plan_edit'
get 'wktraining/admin', :to => 'wktraining#index', :defaults => { :t_tab => 'admin' }
get 'wktraining/requirements/new', :to => 'wktraining#requirement_new'
get 'wktraining/catalog/new', :to => 'wktraining#course_new'
get 'wktraining/catalog/:id/edit', :to => 'wktraining#course_edit'
get 'wktraining/catalog/:id/sessions/new', :to => 'wktraining#session_new'
get 'wktraining/completions/new', :to => 'wktraining#completion_new'
get 'wktraining/sessions/:id/edit', :to => 'wktraining#session_edit'
get 'wktraining/employees/:id', :to => 'wktraining#employees'
post 'wktraining/course_save', :to => 'wktraining#course_save'
post 'wktraining/course_save/:id', :to => 'wktraining#course_save'
post 'wktraining/course_archive/:id', :to => 'wktraining#course_archive'
post 'wktraining/session_status/:id', :to => 'wktraining#session_status'
post 'wktraining/attendee_save/:id', :to => 'wktraining#attendee_save'
post 'wktraining/completion_save', :to => 'wktraining#completion_save'
get 'wkonboarding/templates/new', :to => 'wkonboarding#template_new'
get 'wkonboarding/templates/:id/edit', :to => 'wkonboarding#template_edit'
post 'wkonboarding/template_task_save', :to => 'wkonboarding#template_task_save'
post 'wkonboarding/template_task_add', :to => 'wkonboarding#template_task_add'
post 'wkonboarding/checklists', :to => 'wkonboarding#checklist_start'
post 'wkonboarding/task_update', :to => 'wkonboarding#task_update'
get 'wkhrdocument/categories/new', :to => 'wkhrdocument#category_new'
get 'wkhrdocument/categories/:id/edit', :to => 'wkhrdocument#category_edit'
get 'wkworkforce/allocations/:id', :to => 'wkworkforce#allocation_show'
get 'wkworkforce/workload/:id', :to => 'wkworkforce#workload_show'

get 'wkpublicholiday/calendars/:id', :to => 'wkpublicholiday#calendar_show'
get 'wkhrdocument/:id', :to => 'wkhrdocument#show'
get 'wkworkforce/projects/:id', :to => 'wkworkforce#project_show'
get 'wkworkforce/reports', :to => 'wkworkforce#reports'
get 'wkworkforce/reports/:slug', :to => 'wkworkforce#report_show'
get 'wktraining/catalog/:id', :to => 'wktraining#course_show'
get 'wkperformance/plans/:id', :to => 'wkperformance#plan_show'
get 'wkpayrolladmin/payslip_templates/:id', :to => 'wkpayrolladmin#payslip_template_show'
get 'wkrecruitment/candidates/:id', :to => 'wkrecruitment#candidate_show'
get 'wkrecruitment/applications/:id', :to => 'wkrecruitment#application_show'

# Organisation master data screens (departments, job grades, positions, cost centers).
get 'wkorg/departments', :to => 'wkorg#index', :defaults => { :type => 'DP' }
get 'wkorg/departments/new', :to => 'wkorg#new', :defaults => { :type => 'DP' }
get 'wkorg/departments/:id/edit', :to => 'wkorg#edit', :defaults => { :type => 'DP' }
post 'wkorg/departments', :to => 'wkorg#save', :defaults => { :type => 'DP' }
post 'wkorg/departments/:id', :to => 'wkorg#save', :defaults => { :type => 'DP' }
post 'wkorg/departments/:id/delete', :to => 'wkorg#destroy', :defaults => { :type => 'DP' }
get 'wkorg/job_grades', :to => 'wkorg#index', :defaults => { :type => 'JG' }
get 'wkorg/job_grades/new', :to => 'wkorg#new', :defaults => { :type => 'JG' }
get 'wkorg/job_grades/:id/edit', :to => 'wkorg#edit', :defaults => { :type => 'JG' }
post 'wkorg/job_grades', :to => 'wkorg#save', :defaults => { :type => 'JG' }
post 'wkorg/job_grades/:id', :to => 'wkorg#save', :defaults => { :type => 'JG' }
post 'wkorg/job_grades/:id/delete', :to => 'wkorg#destroy', :defaults => { :type => 'JG' }
get 'wkorg/positions', :to => 'wkorg#index', :defaults => { :type => 'PS' }
get 'wkorg/positions/new', :to => 'wkorg#new', :defaults => { :type => 'PS' }
get 'wkorg/positions/:id/edit', :to => 'wkorg#edit', :defaults => { :type => 'PS' }
post 'wkorg/positions', :to => 'wkorg#save', :defaults => { :type => 'PS' }
post 'wkorg/positions/:id', :to => 'wkorg#save', :defaults => { :type => 'PS' }
post 'wkorg/positions/:id/delete', :to => 'wkorg#destroy', :defaults => { :type => 'PS' }
get 'wkorg/cost_centers', :to => 'wkorg#index', :defaults => { :type => 'CC' }
get 'wkorg/cost_centers/new', :to => 'wkorg#new', :defaults => { :type => 'CC' }
get 'wkorg/cost_centers/:id/edit', :to => 'wkorg#edit', :defaults => { :type => 'CC' }
post 'wkorg/cost_centers', :to => 'wkorg#save', :defaults => { :type => 'CC' }
post 'wkorg/cost_centers/:id', :to => 'wkorg#save', :defaults => { :type => 'CC' }
post 'wkorg/cost_centers/:id/delete', :to => 'wkorg#destroy', :defaults => { :type => 'CC' }
get 'wkorg/legal_entities', :to => 'wkorg#index', :defaults => { :type => 'LE' }
get 'wkorg/locations', :to => 'wkorg#locations'
get 'wkorg/locations/new', :to => 'wkorg#location_new'
get 'wkorg/locations/:id/edit', :to => 'wkorg#location_edit'
get 'wkorg/skills', :to => 'wkorg#skills'
get 'wkorg/skills/new', :to => 'wkorg#new', :defaults => { :type => 'SK' }
get 'wkorg/skills/:id/edit', :to => 'wkorg#edit', :defaults => { :type => 'SK' }
post 'wkorg/skills', :to => 'wkorg#save', :defaults => { :type => 'SK' }
post 'wkorg/skills/:id', :to => 'wkorg#save', :defaults => { :type => 'SK' }
get 'wkorg/legal_entities/new', :to => 'wkorg#new', :defaults => { :type => 'LE' }
get 'wkorg/legal_entities/:id/edit', :to => 'wkorg#edit', :defaults => { :type => 'LE' }
post 'wkorg/legal_entities', :to => 'wkorg#save', :defaults => { :type => 'LE' }
post 'wkorg/legal_entities/:id', :to => 'wkorg#save', :defaults => { :type => 'LE' }
post 'wkorg/legal_entities/:id/delete', :to => 'wkorg#destroy', :defaults => { :type => 'LE' }
get 'wkpayrolladmin/:id', :to => 'wkpayrolladmin#payslip_show'
get 'wkannouncement/:id/status', :to => 'wkannouncement#status'
get 'wkonboarding/tasks', :to => 'wkonboarding#index'
get 'wktraining/sessions/:id', :to => 'wktraining#session_show'
get 'wktraining/admin/requirements', :to => 'wktraining#requirements'
get 'wktraining/admin/requirements/new', :to => 'wktraining#requirement_new'
get 'wkpublicholiday/selections', :to => 'wkpublicholiday#selections'
post 'wkpublicholiday/selections/close', :to => 'wkpublicholiday#selections_close'
get 'wkmyattendance/import', :to => 'wkhrimport#attendance_new'
post 'wkmyattendance/import', :to => 'wkhrimport#upload', :slug => 'attendance'
get 'wkmyattendance/records/new', :to => 'wkattendancerequests#records_new'

# Holiday setup: calendar page, holiday forms, occurrences and per-person settings.
post 'wkholidayadmin/calendars', :to => 'wkpublicholiday#calendar_save'
patch 'wkholidayadmin/calendars/:id', :to => 'wkpublicholiday#calendar_save'
post 'wkholidayadmin/calendars/:id/archive', :to => 'wkpublicholiday#calendar_archive'
post 'wkholidayadmin/calendars/:id/assignments', :to => 'wkpublicholiday#calendar_assign'
post 'wkholidayadmin/assignments/:id/end', :to => 'wkpublicholiday#assignment_end'
post 'wkholidayadmin/categories', :to => 'wkpublicholiday#category_save'
patch 'wkholidayadmin/categories/:id', :to => 'wkpublicholiday#category_save'
post 'wkholidayadmin/calendars/:calendar_id/holidays', :to => 'wkholidayadmin#holiday_save'
patch 'wkholidayadmin/holidays/:id', :to => 'wkholidayadmin#holiday_save'
post 'wkholidayadmin/holidays/:id/deactivate', :to => 'wkholidayadmin#holiday_deactivate'
post 'wkholidayadmin/holidays/:id/archive', :to => 'wkholidayadmin#holiday_archive'
post 'wkholidayadmin/holidays/:id/duplicate', :to => 'wkholidayadmin#holiday_duplicate'
post 'wkholidayadmin/holidays/:id/publish', :to => 'wkholidayadmin#holiday_publish'
post 'wkholidayadmin/holidays/:id/occurrences', :to => 'wkholidayadmin#occurrence_create'
patch 'wkholidayadmin/occurrences/:id', :to => 'wkholidayadmin#occurrence_update'
post 'wkholidayadmin/occurrences/:id/cancel', :to => 'wkholidayadmin#occurrence_cancel'
post 'wkholidayadmin/employees/:user_id/overrides', :to => 'wkholidayadmin#employee_override_save'
post 'wkholidayadmin/employees/:user_id/work_calendars', :to => 'wkholidayadmin#employee_work_calendar_save'
post 'wkholidayadmin/groups/:id/members', :to => 'wkholidayadmin#member_add'
post 'wkholidayadmin/group_members/:id/end', :to => 'wkholidayadmin#member_end'
post 'wkholidayadmin/groups/:id/calendars', :to => 'wkholidayadmin#group_calendar_assign'
get 'wkholidayadmin/groups/:id/holidays/new', :to => 'wkholidayadmin#holiday_new'
post 'wkperformance/cycles/:id/complete', :to => 'wkperformance#cycle_complete'
post 'wkperformance/cycles/:id/cancel', :to => 'wkperformance#cycle_cancel'
post 'wkperformance/reviews/:id/request_feedback', :to => 'wkperformance#review_request_feedback'
post 'wkperformance/templates/standard', :to => 'wkperformance#template_standard'
post 'wkperformance/plan_objectives/:id/status', :to => 'wkperformance#plan_objective_status'
post 'wkperformance/plans/:id/checkpoints', :to => 'wkperformance#plan_add_checkpoint'
post 'wkperformance/plans/:id/extend', :to => 'wkperformance#plan_extend'
post 'wkperformance/plans/:id/close', :to => 'wkperformance#plan_close'
post 'wkperformance/plans/:id/cancel', :to => 'wkperformance#plan_cancel'
post 'wkperformance/reviews/:id/reassign', :to => 'wkperformance#review_reassign'
post 'wkperformance/reviews/:id/add_attachment', :to => 'wkperformance#review_add_attachment'
get 'wkperformance/reviews/:id/attachments/:attachment_id', :to => 'wkperformance#review_attachment'
patch 'wkperformance/reviews/:id/self', :to => 'wkperformance#review_self'
post 'wkperformance/reviews/:id/self', :to => 'wkperformance#review_self'
post 'wkorg/locations', :to => 'wkorg#location_save'
post 'wkorg/locations/:id', :to => 'wkorg#location_save'
get 'wkaccess/webhooks', :to => 'wkwebhooks#index'
get 'wkaccess/webhooks/new', :to => 'wkwebhooks#new'
post 'wkaccess/webhooks', :to => 'wkwebhooks#save'
