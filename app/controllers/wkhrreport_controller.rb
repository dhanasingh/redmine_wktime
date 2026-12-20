class WkhrreportController < WkbaseController
  menu_item :wkattendance
  include WktimeHelper

  before_action :require_login
  before_action :check_report_perm

  def index
    @groups = WkHrReport.grouped
    @report_count = WkHrReport.all.size
  end

  def show
    @report = WkHrReport.find(params[:slug])
    if @report.nil?
      render_403
      return
    end
    load_context
    WkHrReport.reset_cache!
    @rows = WkHrReport.rows(@report, @ctx)
    @departments = WkCrmEnumeration.where(:enum_type => 'DP').order(:name).to_a
    @locations = WkLocation.order(:name).to_a
    @department_name = @departments.detect { |d| d.id.to_s == @department_id.to_s }.try(:name)
    @location_name = @locations.detect { |l| l.id.to_s == @location_id.to_s }.try(:name)
  end

  def export
    @report = WkHrReport.find(params[:slug])
    if @report.nil?
      render_403
      return
    end
    load_context
    WkHrReport.reset_cache!
    rows = WkHrReport.rows(@report, @ctx)
    data = ([@report.columns] + rows.map { |r| r.map { |c| c.to_s } }).map do |line|
      line.map { |cell| "\"#{cell.to_s.gsub('"', '""')}\"" }.join(',')
    end.join("\n")
    send_data(data, :type => 'text/csv; header=present', :filename => "#{@report.slug}.csv")
  end

  private

  def check_report_perm
    render_403 unless validateERPPermission('V_REPORT') || validateERPPermission('A_EMP') || validateERPPermission('A_ATTEND')
  end

  def load_context
    @as_of = params[:as_of].present? ? (Date.parse(params[:as_of]) rescue Date.current) : Date.current
    @from = params[:from].present? ? (Date.parse(params[:from]) rescue Date.current.beginning_of_month) : Date.current.beginning_of_month
    @to = params[:to].present? ? (Date.parse(params[:to]) rescue Date.current.end_of_month) : Date.current.end_of_month
    @department_id = params[:department_id].presence
    @location_id = params[:location_id].presence
    @ctx = { :as_of => @as_of, :from => @from, :to => @to,
             :department_id => @department_id, :location_id => @location_id }
  end
end
