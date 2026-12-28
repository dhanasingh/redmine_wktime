# Webinar on ERPmine – Time & Expense, July 28th, 2026,(11:30 AM GMT)
 
Please click here to register if interested,
[[([https://us02web.zoom.us/meeting/register/tDGqqIVxTS-4go4SdVm8LA](https://us02web.zoom.us/meeting/register/ptjut3YYSSuwRz8gztU_8w))]
 
**Topics**:
-  Attachments to Time & Expense
-  Project based approvals
-  Minimum maximum validation on holidays
-  Issue logger on /off
-  Map on timesheet
-  Start / Stop button on time entries
-  Timesheet Report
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

- Unpack the zip file to the plugins folder of Redmine. The folder name must be `erpmine`, so rename it if you got the plugin from GitHub

- For a new server, first complete the Redmine installation (db migration and default data) and then add ERPmine

- When upgrading from v5.1.2 or older, note that the plugin folder is now `erpmine` instead of `redmine_wktime`
  1. Stop Redmine and move the old `redmine_wktime` folder out of the plugins folder
  2. Copy `config/config.yml` from the old folder to the `erpmine` folder
  3. Update the ERPmine Resident plugin and the Sidebar White theme together with ERPmine
  4. Run all the commands below before starting Redmine. The db migration also moves the existing settings to the new name

- Run the following command to install the gems
  ```sh
  bundle install
  ```

- Run the following command for db migration
  ```sh
  bundle exec rake redmine:plugins:migrate NAME=erpmine RAILS_ENV=production
  ```

- Run the following command to compile the assets
  ```sh
  bundle exec rake assets:precompile RAILS_ENV=production
  ```

- When upgrading to v5.2, run the following command to update the weekly status of existing time and expense entries (Optional)
  ```sh
  bundle exec rake erpmine:update_missing_te_status RAILS_ENV=production
  ```

- Run the following command to load default data (Optional)
  ```sh
  bundle exec rake erpmine:load_default_data RAILS_ENV=production
  ```

- Please make sure public/plugin_asset/erpmine has proper access.

- For rufus-scheduler to work, the rails application should be up all the time.
  If an apache passenger module is used then make sure the following settings are made
    1. PassengerMinInstances 1
    2. RailsAppSpawnerIdleTime 0
    3. PassengerPreStart https://rails-app-url/

## Downgrading from v5.2 to v5.1.2

- If nothing was entered after the upgrade, restore the database backup taken before it and skip the db command below

- To keep the data entered in v5.2
  1. Stop Redmine and take a backup of the database
  2. Run the following command while the `erpmine` folder is still in the plugins folder
     ```sh
     bundle exec rake redmine:plugins:migrate NAME=erpmine VERSION=20260701000000 RAILS_ENV=production
     ```
  3. Move the `erpmine` folder out of the plugins folder and put the old `redmine_wktime` folder back. If the encryption key was changed in v5.2, copy `config/config.yml` to the old folder
  4. Go back to ERPmine Resident v2.1.1 and Sidebar White v2.1.1, if you use them
  5. Run `bundle install` and `bundle exec rake assets:precompile RAILS_ENV=production`, and then start Redmine

- After the downgrade
  - A product keeps only its first attribute group, and an inventory item only its first attribute
  - Partially submitted sheets become New, partially approved sheets become Submitted and partially rejected sheets become Rejected

## Uninstallation

- When uninstalling the plugin, be sure to remove the db changes by running
  ```sh
  bundle exec rake redmine:plugins:migrate NAME=erpmine VERSION=0 RAILS_ENV=production
  ```

## Compatibility Matrix

| **Redmine** | **ERPmine** |
|-------------|-------------|
| 7.0.0 | 5.0, 5.1, 5.1.1, 5.1.2, 5.2 |
| 6.1.x | 4.9.1, 4.9.2, 4.9.3, 4.9.4 |
| 6.0.x | 4.8, 4.8.1, 4.8.2, 4.8.3, 4.8.4, 4.8.5, 4.9 |
| 5.1.x | 4.7.1, 4.7.2, 4.7.3, 4.7.4, 4.7.5, 4.7.6 |
| 5.0.x | 4.5.2, 4.6, 4.7 |
| 4.2.0 | 4.2.1, 4.3, 4.3.1, 4.4, 4.4.1, 4.5, 4.5.1 |
| 4.1.1 | 4.0.2, 4.0.3, 4.0.4, 4.1, 4.1.1, 4.2 |
| 4.1.0 | 3.9.1, 3.9.2, 3.9.3, 4.0 |
| 4.0.x | 3.4, 3.5, 3.6, 3.7, 3.8, 3.9 |
| 3.4.x | 2.9, 3.0, 3.1, 3.2, 3.3 |

## Release Notes for v5.2

- **Features**
  ```text
  - Added product variants
  - Added webhook support
  - Added custom template (DOCX) export for sales quotes
  - Added card view for lists
  - Removed intermediate page when creating Invoice, Quote, Purchase Order
  - Show individual status instead of weekly status in the Spent Time list
  - Filter logged hours by selected project in the Time list
  - Added partial submission, approval and rejection timesheets
  - Added quick access to product setup on new page
  - Updated employer contribution limit in PF report
  ```
- **Bug fixes**
  ```text
  - Fixed member dropdown loading issue in the Timesheet list
  - Fixed expense sheet save error with custom fields
  ```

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

Please provide your rating at [https://www.redmine.org/plugins/erpmine](https://www.redmine.org/plugins/erpmine)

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
