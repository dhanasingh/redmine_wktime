# Webinar on ERPmine – CRM, November 24th, 2026, 11:30 AM GMT
 
Please click here to register if interested,
[https://us02web.zoom.us/meeting/register/7sTyE2jETw6c_qqEWkbOVA]
 
**Topics**:
-  Leads
-  Accounts
-  Contacts
-  Opportunities
-  Activities
-  Sales Quote
-  Reports
-  Mobile App
-----
# ERPmine

This Plugin has the following modules:

**Time and Expense**
- Submit Time & Expense Sheets
- Approve Time & Expense Sheets
- Print Time & Expense Sheets

**Attendance**
- Clock In / Clock Out
- Check Leave Status
- Leave Request
- Integrate with Attendance / Time clock devices
- Schedule Shifts
- Skills
- Referrals
- User Utilization Report

**PayRoll**
- Setup Payroll data
- Generate/Preview Salary
- Payroll Report
- Pay Slip Report
- Payroll Bank Report

**Billing**
- Setup Billable Projects
- Generate/Unbilled Invoices
- Payments
- Print Invoices
- Project profitability Report

**Accounting**
- Create Ledgers
- Post Financial Transaction
- Balance Sheet Report
- Profit & Loss A/c Report
- Trail Balance Report

**CRM**
- Create Leads, Accounts, Contacts, Opportunity and Activity
- Lead Conversion Report
- Sales Activity Report

**Purchasing**
- Create RFQ, Quote, Purchase Order,
- Create Supplier Invoice and Supplier Payments
- Purchasing cycle Report

**Inventory**
- Create Product, Items, Receipts, Assets and Depreciation
- Log Material and Asset Entries
- Stock and Asset Report

**Survey**
- Create Project, Account, Contact, User and General survey
- Recursive survey
- Survey Responses
- Survey Result

**Dashboards**
- Clock in users
- Expense for issues
- Lead generation vs conversion
- Invoice vs Payment
- Assets
- Profit and loss

For more information on features, please refer to the user guide

(https://erpmine.org/attachments/download/223/ERPmine-User-Guide_v4.7.pdf)
## Installation

- Unpack the zip file to the plugins folder of Redmine.

- Run the following command to install the rufus-scheduler gem
  ```sh
  bundle install
  ```

- Run the following command for db migration
  ```sh
  bundle exec rake redmine:plugins:migrate NAME=redmine_wktime RAILS_ENV=production
  ```

- Run the following command to load default data
  ```sh
  bundle exec rake erpmine:load_default_data RAILS_ENV=production
  ```

- Please make sure public/plugin_asset/redmine_wktime has proper access.

- For rufus-scheduler to work, the rails application should be up all the time.
  If an apache passenger module is used then make sure the following settings are made
    1. PassengerMinInstances 1
    2. RailsAppSpawnerIdleTime 0
    3. PassengerPreStart https://rails-app-url/

## Uninstallation

- When uninstalling the plugin, be sure to remove the db changes by running
  ```sh
  bundle exec rake redmine:plugins:migrate NAME=redmine_wktime VERSION=0 RAILS_ENV=production
  ```

## Compatibility Matrix

| **Redmine** | **ERPmine** |
|-------------|-------------|
| 7.0.0 | 5.0, 5.1, 5.1.1, 5.1.2 |
| 6.1.x | 4.9.1, 4.9.2, 4.9.3, 4.9.4 |
| 6.0.x | 4.8, 4.8.1, 4.8.2, 4.8.3, 4.8.4, 4.8.5, 4.9 |
| 5.1.x | 4.7.1, 4.7.2, 4.7.3, 4.7.4, 4.7.5, 4.7.6 |
| 5.0.x | 4.5.2, 4.6, 4.7 |
| 4.2.0 | 4.2.1, 4.3, 4.3.1, 4.4, 4.4.1, 4.5, 4.5.1 |
| 4.1.1 | 4.0.2, 4.0.3, 4.0.4, 4.1, 4.1.1, 4.2 |
| 4.1.0 | 3.9.1, 3.9.2, 3.9.3, 4.0 |
| 4.0.x | 3.4, 3.5, 3.6, 3.7, 3.8, 3.9 |
| 3.4.x | 2.9, 3.0, 3.1, 3.2, 3.3 |

## Release Notes for v5.1.2

- **Features**
  ```text
  - Added material bulk entry feature in new log page.
  - Added ERPmine MCP tools.
  ```
- **Bug fixes**
  ```text
  - Moved Devices tab to HR module.
  ```

## Patch Notes — 2026-12-04

Run the plugin migrations after updating:

```sh
bundle exec rake redmine:plugins:migrate NAME=redmine_wktime RAILS_ENV=production
```

- **Leave status column:** added `wk_leave_reqs.status` (latest `wk_statuses.status`, kept in sync on every status change); existing rows are backfilled by the migration.
- **HR hub:** leave counters now use `WkLeaveReq`/`status`; team list reads `users.parent_id`. Company-wide counts and invoices are limited to `A_EMP`/`M_BILL` users.
- **Employee save:** success/error flash corrected and the edit redirect includes the user id.
- **Profile:** `wkuser/profile` route added; honours `user_id` (viewing others requires `A_EMP`).
- **Employee directory:** paginated; role name displayed correctly; restricted to `A_EMP`.
- **Public invoice:** `public_token` is generated for customer invoices and existing rows are backfilled; `GET /wkinvoice/public/:token` renders without login.
- **Exchange rates:** manual/Auto flag keyed by row (stable across add/delete); update is now `POST`; `sync_rates` requires `M_BILL`.
- **Bulk email:** requires CRM permission (`B_CRM_PRVLG` or `A_CRM_PRVLG`).

Completing the "Added Enterprise Enhancements" items that were previously schema-only shells:

- **CRM Contact / CRM Company on issues:** `WkIssue` now has `crm_contact` / `crm_account` associations and `contact_id` / `account_id` are permitted; values render on the issue detail page.
- **Custom fields:** `WkInvoice`, `WkCrmContact` and `WkOpportunity` are now `acts_as_customizable`; `WkExpenseCustomField` values are included for expense entries. A shared form partial (`wkbase/_custom_field_values`) renders them on the invoice, contact and opportunity forms and their values are saved.
- **Recurring invoices:** `is_recurring` / `recurrence_interval` are editable on customer invoices; `WkInvoice#build_recurring_copy` and `WkInvoice#next_recurrence_date` are available. Generate due invoices with:
  ```sh
  bundle exec rake redmine:wktime:generate_recurring_invoices RAILS_ENV=production
  ```
- **Project recurring budget:** `recurring_budget` and `budget_alert_percent` are now saved via `WkProject` safe attributes; `WkProject#budget_alert_reached?` compares this month's expenses + customer invoices against the threshold.
- **Locked contracts:** `is_locked` is editable by `M_BILL` users and a locked contract rejects edits to its project/parent/dates (`error_wk_contract_locked`).
- **Invoice template:** `WkInvoice#render_template` replaces `{{invoice_number}}`, `{{client_name}}`, `{{total_amount}}`, `{{currency}}`, `{{due_date}}`, `{{invoice_date}}`, `{{status}}` (deterministic string replacement, no regex) and is used by the public invoice page.
- **Invoice calendar:** server-side month view at `GET /wkinvoice/calendar` (`wkinvoice#calendar`).
- **Resource planner:** server-backed page at `GET /wktime/planner` with `POST /wktime/update_planner_booking` (permission-checked via issue visibility/editability) for Start/Due date changes; the old client-side placeholder panel is replaced by a link to this page.
- **Kanban / CSV / vCard are server-side:** CSV uses the existing `format.csv` responses; contacts export as a real `.vcf` via `GET /wkcrmcontact/vcard`; opportunities render a real Kanban board via `GET /wkopportunity?view=kanban` using the same filtered query. The old DOM-scraping buttons were removed.
- **SSRF protection:** all outbound HTTP (exchange-rate providers and the CRM webhook) goes through `WkSafeHttp`, which allows only `http`/`https` to public addresses and blocks loopback, private, link-local, CGNAT and metadata ranges, credentials in URLs, and well-known service ports.

### HR module — real data pages (replaces earlier placeholder screens)

Run the plugin migrations to create the new tables/columns:

```sh
bundle exec rake redmine:plugins:migrate NAME=redmine_wktime RAILS_ENV=production
```

- **Organization** (`GET /wkuser/organization`, `A_EMP`): manage Departments (`DP`), Positions (`PS`), Job Grades (`JG`) and Cost Centers (`CC`) with inline create/update/delete; Locations and Skills show live data. Deleting an org unit that is assigned to employees is blocked. Employees are assigned position/job grade/cost center on the employee form (`wk_users.position_id`, `job_grade_id`, `cost_center_id`).
- **Org Chart** (`GET /wkuser/org_chart`, `A_EMP`): full recursive hierarchy from `users.parent_id` (previously two levels only), showing each person's role and department.
- **Training & Certifications** (`GET /wktraining`): real course catalogue and assignments backed by `wk_trainings` and `wk_training_assignments`. Employees see their own assignments and update status; `A_EMP` users manage courses, assign courses to multiple employees, and view team/completion stats.
- **Onboarding** (`GET /wkonboarding`): real per-employee checklist backed by `wk_onboarding_tasks` with progress bar, add/complete/delete, and "generate from template" driven by the configurable `wktime_onboarding_template` setting (Attendance settings tab). Employees can complete their own tasks; `A_EMP` users manage any employee's checklist.
- **Search safety:** employee and scheduling name searches now use bound parameters, so an apostrophe (e.g. `O'Brien`) no longer errors and input cannot alter the SQL. The exchange-rate editor tolerates missing form parameters instead of raising.
- **AI Integration** (Settings → *AI Integration*): choose the AI provider explicitly — **Auto-detect** (default), a specific plugin (Redmine Sensei / AI Assistant / AI Helper), or **Disabled** — so you control which service receives employee data. The tab shows live installed/enabled/configured state and model per plugin, plus a **Verify Connection** button that performs a real round-trip and reports the provider, model, latency, reply and any error verbatim. A separate read-only MCP panel reports whether `redmine_mcp` is installed and how many ERPmine endpoints are registered (156); MCP is a tool protocol, not an AI provider, so it cannot be verified here. If the chosen provider fails, the daily log still saves the raw activity (no AI summary) and records no provider/model.
- **Logout Configuration** (Settings → *Logout Configuration*): admin controls the logout prompt, the login gate, and the **questionnaire** (`wktime_logout_questions`, one question per line, append `|optional` to make a question non-mandatory; blank falls back to three defaults). On logout the user sees the activity Redmine already recorded for the day, then answers the questions.
- **Daily Work Log** (`GET /wkdailylog`): the optional logout prompt and the optional login gate are backed by `wk_daily_logs`. The gate checks only the **previous working day** (weekends and configured public holidays are skipped, days before the account was created are ignored) and treats a *missing* row the same as a skipped one, so it cannot be bypassed by closing the browser. It intercepts **full-page HTML GET navigation only** — POSTs, XHR, JSON, CSV, PDF and attachment downloads are never redirected. The lookup is memoised per request, uses the user's own timezone for "today", and visiting `/wkdailylog/pending` with nothing outstanding redirects home instead of showing a misleading page. Each answer is stored in `wk_daily_log_answers` with a snapshot of the question text (so editing the questionnaire later never rewrites history), and the objective record is kept in `wk_daily_logs.compiled_raw` alongside the AI-formatted `compiled_summary` for audit.
- **Old URLs kept working:** `GET /wkuser/training` and `GET /wkuser/onboarding` serve the real pages directly (same controllers as `/wktraining` and `/wkonboarding`), so existing bookmarks and links do not break and nothing 404s.

## Customization

For any Customization/Support, please contact us, our consulting team will be happy to help you

Adhi Software Pvt Ltd
12/B-35, 6th Cross Road
SIPCOT IT Park, Siruseri
Chengalpattu Dist
Tamilnadu - 603103
India

Website: [https://www.adhisoftware.co.in](https://www.adhisoftware.co.in)
Email: info@adhisoftware.co.in
Phone: +91 44 46612534

Here are the Customizations we have done for our clients:
1. Monthly Calendar - Puny Human
2. Supervisor Approvals - Fotonation
3. Hide Modules and Limit Non Submission Mail - Lyra Network

Please provide your rating at [https://www.redmine.org/plugins/wk-time](https://www.redmine.org/plugins/wk-time)

## Resources

**User guide**:

- [http://erpmine.org/attachments/download/115/ERPmine-User-Guide_v4.5.pdf](http://erpmine.org/attachments/download/115/ERPmine-User-Guide_v4.5.pdf)

**Overview presentation in open office format**:

- [https://erpmine.org/documents/1](https://erpmine.org/documents/1)

**Training Videos**:

- [https://www.youtube.com/watch?v=CUsSOdnNq70](https://www.youtube.com/watch?v=CUsSOdnNq70)
- [https://www.youtube.com/watch?v=hTgDepFzGXY](https://www.youtube.com/watch?v=hTgDepFzGXY)
- [https://www.youtube.com/watch?v=5IgBbhrVF4k](https://www.youtube.com/watch?v=5IgBbhrVF4k)
- [https://www.youtube.com/watch?v=ik4jgTMtbvU](https://www.youtube.com/watch?v=ik4jgTMtbvU)
- [https://www.youtube.com/watch?v=weZk70ReZXA]

**For more**:

- [http://erpmine.org/projects/erpmine/wiki/Resources](http://erpmine.org/projects/erpmine/wiki/Resources)

---

## Added Enterprise Enhancements

- **Users → General Details Fieldset:** Displays `Join date`, `Termination date`, `Birth date`, `Billing rate`, `Billing currency`, `Gender`, `Location`, and `Department` directly on Redmine's **Users → General** form (`view_users_form`).
- **Configurable Currencies Tab:** Dedicated **Currencies** tab in plugin settings (`wktime_custom_currencies`) with automatic deduplication.
- **CRM & Deals:**
  - `Toggle Kanban View` (pipeline & cards) on `/wkopportunity` and `/wkcrm`
  - `Export CSV` and `Export vCard` buttons
  - Live `Quick filter...` + `Save Filter Preset` / `Load Preset`
  - **CRM Contact** & **CRM Company** fields on Redmine issues (`wk_issues.contact_id`, `account_id`)
  - `Bulk Email` UI (`POST /wkcrm/bulk_email`, `WkCrmMailer`) & `WkWebhook` (`CRM Webhook URL` in CRM settings)
  - `WkCrmContactCustomField` & `WkOpportunityCustomField`
- **Invoices, Expenses & Project Billing:**
  - Payment status badges (`Paid`, `Overdue`, `Draft`), `Print / Save PDF`, and `Invoice Calendar` view
  - Recurring invoices (`is_recurring`, `recurrence_interval`), `WkInvoiceMailer`, and secure public view (`GET /wkinvoice/public/:token`)
  - Token-based invoice template setting (`wktime_invoice_template`, `{{token}}` placeholders — not Liquid), `WkInvoiceCustomField`, and `WkExpenseCustomField`
  - Recurring monthly budget & alert threshold (`wk_projects.recurring_budget`, `budget_alert_percent`)
- **Resource & Planning:**
  - **My Resource Bookings (ERPmine)** widget for **My Page**
  - Server-backed **Resource Planner** page at `GET /wktime/planner` listing the current user's assigned issues with editable Start/Due dates (`POST /wktime/update_planner_booking`, permission-checked)
- **Sample Data Rake Task:**
  ```bash
  bundle exec rake redmine:wktime:sample_data RAILS_ENV=production
  ```
  Idempotent — safe to re-run. Seeds demo data so the HR pages are not empty:
  HR user details (join/birth date, billing rate, currency, gender, employee id),
  Departments (`DP`), Positions (`PS`), Job Grades (`JG`), Cost Centers (`CC`) with
  employee assignment, 4 training courses (2 mandatory) with assignments, and an
  onboarding checklist per employee (taken from `wktime_onboarding_template` when set).
  It aborts with a clear message if the plugin migrations have not been run.
