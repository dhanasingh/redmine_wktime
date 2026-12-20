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

module ReportSalesFunnel
  include WkreportHelper

  # One row per sales stage: opportunity count, amount and probability
  # weighted amount. Only opportunities closing inside the range count.
  def calcReportData(user_id, group_id, projId, from, to, location_id = nil)
    from = from.present? ? from.to_date : Date.current.beginning_of_month
    to = to.present? ? to.to_date : Date.current.end_of_month
    opportunities = WkOpportunity.where(:close_date => from..to).to_a
    if projId.present? && projId.to_i > 0
      opportunities = opportunities.select { |o| o.parent_type == 'WkAccount' && o.parent_id.to_i == projId.to_i }
    end
    helper = Object.new.extend(WkopportunityHelper)
    stage_names = helper.getSaleStageHash
    rows = {}
    WkOpportunity.column_names # touch the class so the constant is loaded
    opportunities.each do |opportunity|
      stage = helper.get_sales_stage(opportunity)
      stage = 'P' if stage.blank?
      row = (rows[stage] ||= { :stage => stage, :name => stage_names[stage].to_s, :count => 0,
                              :amount => 0.0, :weighted => 0.0 })
      probability = opportunity.probability.to_f
      amount = opportunity.amount.to_f
      row[:count] += 1
      row[:amount] += amount
      row[:weighted] += amount * probability / 100.0
    end
    ordered = stage_names.keys.map { |stage| rows[stage] }.compact
    { :rows => ordered, :from => from.strftime('%d-%b-%Y'), :to => to.strftime('%d-%b-%Y'),
      :total_count => opportunities.size,
      :total_amount => opportunities.sum { |o| o.amount.to_f },
      :total_weighted => opportunities.sum { |o| o.amount.to_f * o.probability.to_f / 100.0 } }
  end

  def getExportData(user_id, group_id, projId, from, to, location_id = nil)
    reportData = calcReportData(user_id, group_id, projId, from, to, location_id)
    data = { :headers => { :stage => l(:label_txn_sales_stage), :count => l(:label_opportunity_plural),
                           :amount => l(:field_amount), :weighted => l(:label_wk_crm_weighted_amount) }, :data => [] }
    reportData[:rows].each do |row|
      data[:data] << { :stage => row[:name], :count => row[:count],
                       :amount => format('%.2f', row[:amount]), :weighted => format('%.2f', row[:weighted]) }
    end
    data
  end

  def pdf_export(data)
    pdf = ITCPDF.new(current_language, 'L')
    pdf.add_page
    row_height = 8
    page_width = pdf.get_page_width
    table_width = page_width - pdf.get_original_margins['left'] - pdf.get_original_margins['right']
    width = table_width / [data[:headers].length, 1].max
    pdf.SetFontStyle('B', 13)
    pdf.RDMMultiCell(table_width, 5, data[:location].to_s, 0, 'C')
    pdf.RDMMultiCell(table_width, 5, l(:label_wk_crm_sales_funnel) + ' ' + l(:label_report), 0, 'C')
    pdf.RDMMultiCell(table_width, 5, "#{data[:from]} #{l(:label_date_to)} #{data[:to]}", 0, 'C')
    logo = data[:logo]
    pdf.Image(logo.diskfile.to_s, page_width - 50, 15, 30, 25) if logo.present?
    pdf.ln(10)
    pdf.SetFontStyle('B', 8)
    pdf.set_fill_color(230, 230, 230)
    data[:headers].each { |_key, value| pdf.RDMCell(width, row_height, value.to_s, 1, 0, 'C', 1) }
    pdf.ln
    pdf.set_fill_color(255, 255, 255)
    pdf.SetFontStyle('', 8)
    data[:data].each { |entry| entry.each_value { |value| pdf.RDMCell(width, row_height, value.to_s, 1, 0, 'C', 1) }; pdf.ln }
    pdf.Output
  end
end
