class WkauditController < WkbaseController
  menu_item :wkattendance
  include WktimeHelper

  before_action :require_login

  def index
    unless validateERPPermission('A_EMP')
      render_403
      return
    end
    @action = params[:action_filter].to_s.strip
    @employee_number = params[:employee_number].to_s.strip
    @from = parse_date(params[:from])
    @to = parse_date(params[:to])
    scope = WkHrAuditLog.includes(:user, :employee).recent
    scope = scope.where(:action => @action) if @action.present?
    scope = scope.where(:employee_number => @employee_number) if @employee_number.present?
    scope = scope.where('occurred_at >= ?', @from.beginning_of_day) if @from.present?
    scope = scope.where('occurred_at <= ?', @to.end_of_day) if @to.present?
    @entry_count = scope.count
    @pages = Paginator.new @entry_count, per_page_option, params['page']
    @entries = scope.limit(@pages.per_page).offset(@pages.offset).to_a
    @actions = WkHrAuditLog.distinct.order(:action).pluck(:action)
  end

  private

  def parse_date(value)
    return nil if value.blank?
    Date.parse(value.to_s)
  rescue ArgumentError
    nil
  end
end
