# ERPmine - ERP for service industry
# Copyright (C) 2011-  Adhi software pvt ltd
#
# This program is free software; you can redistribute it and/or
# modify it under the terms of the GNU General Public License
# as published by the Free Software Foundation; either version 2
# of the License, or (at your option) any later version.
#
# This program is distributed in the hope that it will be useful,
# but WITHOUT ANY WARRANTY; without even the implied warranty of
# MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
# GNU General Public License for more details.
#
# You should have received a copy of the GNU General Public License
# along with this program; if not, write to the Free Software
# Foundation, Inc., 51 Franklin Street, Fifth Floor, Boston, MA  02110-1301, USA.

class WkProject < ApplicationRecord

    include Redmine::SafeAttributes
    belongs_to :project
    safe_attributes 'is_issueSurvey_allowed', 'project_id', 'billing_rate', 'billing_currency', 'is_billable', 'profit_overhead_percentage', 'allow_consumed_items',
                    'recurring_budget', 'budget_alert_percent'

    def budget_alert_reached?
      return false if recurring_budget.blank? || budget_alert_percent.blank?
      return false unless recurring_budget.to_f > 0

      month_range = Date.current.beginning_of_month..Date.current.end_of_month
      spent = WkExpenseEntry.where(project_id: project_id, spent_on: month_range).sum(:amount).to_f
      spent += WkInvoiceItem
               .joins(:invoice)
               .where(project_id: project_id, wk_invoices: { invoice_type: 'I', invoice_date: month_range })
               .sum(:original_amount).to_f
      (spent * 100.0 / recurring_budget.to_f) >= budget_alert_percent.to_f
    end
end