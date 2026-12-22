# Attendance requests: correction and timesheet requests an employee raises,
# the team view for a supervisor, and adding an attendance record on behalf of
# an employee.
class WkattendancerequestsController < WkbaseController
  menu_item :wkattendance
  include WktimeHelper

  before_action :require_login

  def requests
    @view = params[:view].to_s == 'team' ? 'team' : 'mine'
    @users = @view == 'team' ? team_users : [User.current]
    user_ids = @users.map(&:id)
    @status = params[:status].to_s
    @kind = params[:kind].to_s
    @from = parse_date(params[:from])
    @to = parse_date(params[:to])

    @rows = []
    unless @kind == 'timesheet'
      corrections = WkAttendanceCorrection.where(:user_id => user_ids).order(:work_on => :desc, :id => :desc).to_a
      corrections = corrections.select { |c| @status == '' || c.state == @status }
      corrections = corrections.select { |c| @from.nil? || c.work_on >= @from }
      corrections = corrections.select { |c| @to.nil? || c.work_on <= @to }
      corrections.each { |c| @rows << correction_row(c) }
    end
    unless @kind == 'correction'
      timesheets = WkTimesheetRequest.where(:user_id => user_ids).recent.to_a
      timesheets = timesheets.select { |t| @status == '' || t.state == @status }
      timesheets = timesheets.select { |t| @from.nil? || t.to_date >= @from }
      timesheets = timesheets.select { |t| @to.nil? || t.from_date <= @to }
      timesheets.each { |t| @rows << timesheet_row(t) }
    end
    @rows = @rows.sort_by { |row| row[:requested_at] || Time.at(0) }.reverse
    @row_pages = Paginator.new @rows.size, per_page_option, params['page']
    @rows = @rows.slice(@row_pages.offset, @row_pages.per_page) || []
  end

  def period_submit
    from_date = parse_date(params[:from]) || Date.current.beginning_of_month
    to_date = parse_date(params[:to]) || Date.current.end_of_month
    request = WkTimesheetRequest.new(:user_id => User.current.id, :from_date => from_date, :to_date => to_date,
                                     :state => 'pending', :requested_at => Time.current)
    if request.save
      flash[:notice] = l(:notice_wk_timesheet_submitted)
    else
      flash[:error] = request.errors.full_messages.join('<br>')
    end
    redirect_to action: 'requests', :view => 'mine'
  end

  def withdraw
    kind = params[:kind].to_s
    record = kind == 'timesheet' ? WkTimesheetRequest.find_by(:id => params[:id]) : WkAttendanceCorrection.find_by(:id => params[:id])
    if record.nil? || record.user_id != User.current.id || record.state != 'pending'
      flash[:error] = l(:notice_not_authorized)
      redirect_to action: 'requests', :view => 'mine'
      return
    end
    record.update_columns(:state => 'withdrawn')
    flash[:notice] = l(:notice_wk_request_withdrawn)
    redirect_to action: 'requests', :view => return_view
  end

  # Where the withdraw button sends the employee back to: the list it was
  # pressed on ('mine' or 'team'), never a URL taken from the request.
  def return_view
    view = params[:view].to_s
    return_to = params[:return_to].to_s
    return 'team' if return_to == 'requests' && view == 'team'
    'mine'
  end

  def records_new
    @employee = params[:employee_id].present? ? User.find_by(:id => params[:employee_id]) : User.current
    if @employee.nil?
      render_403
      return
    end
    unless @employee.id == User.current.id || validateERPPermission('A_ATTEND')
      render_403
      return
    end
    @work_on = parse_date(params[:work_on]) || Date.current
  end

  def record_create
    @employee = params[:employee_id].present? ? User.find_by(:id => params[:employee_id]) : User.current
    if @employee.nil?
      render_403
      return
    end
    unless @employee.id == User.current.id || validateERPPermission('A_ATTEND')
      render_403
      return
    end
    attrs = params[:record] || {}
    work_on = parse_date(attrs[:work_on])
    if work_on.nil?
      flash[:error] = l(:error_wk_attendance_bad_punch)
      redirect_to action: 'records_new', :employee_id => @employee.id
      return
    end
    start_at = combine(work_on, attrs[:start])
    end_at = combine(work_on, attrs[:end])
    hours = parse_hours(attrs[:hours])
    if start_at.present? && end_at.present?
      # An end before the start belongs to the next day (night shift).
      end_at += 1.day if end_at <= start_at
      hours = ((end_at - start_at) / 3600.0).round(2)
    elsif hours.present?
      start_at = nil
      end_at = nil
    else
      flash[:error] = l(:error_wk_attendance_bad_punch)
      redirect_to action: 'records_new', :employee_id => @employee.id
      return
    end
    record = WkAttendance.new(:user_id => @employee.id, :start_time => start_at, :end_time => end_at,
                              :hours => hours, :note => attrs[:note].to_s.strip.presence)
    if record.save
      flash[:notice] = l(:notice_successful_update)
    else
      flash[:error] = record.errors.full_messages.join('<br>')
    end
    redirect_to controller: 'wkmyattendance', action: 'index'
  end

  private

  def team_users
    User.where(:parent_id => User.current.id, :status => User::STATUS_ACTIVE).order(:firstname, :lastname).to_a
  end

  def correction_row(correction)
    { :kind => 'correction', :id => correction.id, :user => correction.user,
      :dates => correction.work_on.to_s, :date_link => { controller: 'wkmyattendance', action: 'index',
                                                         :from => correction.work_on, :to => correction.work_on },
      :details => l(:label_wk_correction_add_missing_time), :details_note => correction.reason.to_s.truncate(80),
      :requested_at => correction.created_at, :state => correction.state,
      :decided_at => (correction.state == 'pending' ? nil : correction.updated_at),
      :withdrawable => correction.user_id == User.current.id && correction.state == 'pending' }
  end

  def timesheet_row(request)
    worked = WkTimesheetRequest.format_hours(request.worked_hours)
    expected = WkTimesheetRequest.format_hours(request.expected_hours)
    { :kind => 'timesheet', :id => request.id, :user => request.user,
      :dates => "#{request.from_date.strftime('%m/%d/%Y')} – #{request.to_date.strftime('%m/%d/%Y')}",
      :date_link => { controller: 'wkmyattendance', action: 'index', :from => request.from_date, :to => request.to_date },
      :details => "#{l(:label_wk_worked)} #{worked} / #{l(:label_wk_expected)} #{expected}",
      :requested_at => request.requested_at || request.created_at, :state => request.state,
      :decided_at => request.decided_at,
      :withdrawable => request.user_id == User.current.id && request.state == 'pending' }
  end

  def parse_date(value)
    return nil if value.blank?
    Date.parse(value.to_s)
  rescue ArgumentError
    nil
  end

  def parse_hours(value)
    text = value.to_s.strip
    return nil if text.empty?
    allowed = ('0'..'9').to_a + ['.', ',']
    return nil if text.chars.any? { |c| !allowed.include?(c) }
    number = text.tr(',', '.').to_f
    number.positive? ? number : nil
  end

  def combine(work_on, time_value)
    text = time_value.to_s.strip
    return nil if text.empty? || !text.include?(':')
    parts = text.split(':')
    hour = parts[0].to_i
    minute = parts[1].to_i
    Time.zone.local(work_on.year, work_on.month, work_on.day, hour, minute, 0)
  end
end
