class WkmyattendanceController < WkbaseController
  menu_item :wkattendance
  include WktimeHelper

  before_action :require_login

  helper_method :fmt_hours

  def index
    @from = params[:from].present? ? parse_date(params[:from]) || Date.current.beginning_of_month : Date.current.beginning_of_month
    @to = params[:to].present? ? parse_date(params[:to]) || Date.current.end_of_month : Date.current.end_of_month
    @punches = WkAttendance.where(:user_id => User.current.id,
                                 :start_time => @from.beginning_of_day..@to.end_of_day).order(:start_time).to_a
    @hours = @punches.sum { |p| p.hours.to_f }.round(2)
    @today_punches = WkAttendance.where(:user_id => User.current.id,
                                        :start_time => Date.current.beginning_of_day..Date.current.end_of_day)
                                 .order(:start_time).to_a
    @today_hours = @today_punches.sum { |p| p.hours.to_f }.round(2)
    @today_expected = fmt_hours(WkPlannerCapacity.day_capacity(User.current.id, Date.current).to_f)
    @today_worked = fmt_hours(@today_hours)
    @today_logged = fmt_hours(TimeEntry.where(:user_id => User.current.id, :spent_on => Date.current).sum(:hours).to_f)
    logged_by_day = TimeEntry.where(:user_id => User.current.id, :spent_on => @from.to_date..@to.to_date)
                             .group(:spent_on).sum(:hours)
    holidays_by_day = WkPublicHoliday.where(:holiday_date => @from.to_date..@to.to_date).to_a
                                    .group_by { |h| h.holiday_date.to_date }
    @days = (@from.to_date..@to.to_date).map do |date|
      expected = WkPlannerCapacity.day_capacity(User.current.id, date).to_f
      day_punches = @punches.select { |p| p.start_time.present? && p.start_time.to_date == date }
      worked = day_punches.sum { |p| p.hours.to_f }.round(2)
      overtime = [worked - expected, 0.0].max.round(2)
      holiday = Array(holidays_by_day[date]).first
      code = if holiday.present?
               :holiday
             elsif expected <= 0
               :non_working
             elsif date > Date.current
               :future
             elsif worked > 0
               :logged
             else
               :missing
             end
      status = if code == :holiday
                 l(:label_wk_att_holiday)
               elsif code == :non_working
                 l(:label_wk_att_day_off)
               elsif code == :future
                 l(:label_wk_att_upcoming)
               elsif code == :logged
                 l(:label_wk_att_logged)
               else
                 l(:label_wk_att_missing)
               end
      { :date => date, :expected => expected, :worked => worked, :overtime => overtime,
        :logged => logged_by_day[date].to_f.round(2), :status => status, :code => code,
        :holiday => holiday, :punches => day_punches }
    end
    expected_total = @days.sum { |d| d[:expected].to_f }
    worked_total = @days.sum { |d| d[:worked].to_f }
    @totals = { :expected => expected_total, :worked => worked_total,
                :difference => worked_total - expected_total,
                :overtime => @days.sum { |d| d[:overtime].to_f },
                :missing => @days.count { |d| d[:code] == :missing } }
    @logged_hours = @punches.sum { |p| p.hours.to_f }.round(2)
    @current_from = Date.current.beginning_of_month
    @current_to = Date.current.end_of_month
    @current_timesheet = WkTimesheetRequest.where(:user_id => User.current.id)
                                           .where('from_date <= ? AND to_date >= ?', @current_from, @current_to)
                                           .recent.first
    @previous_from = @current_from - 1.month
    @previous_to = @current_from - 1.day
    @previous_timesheet = WkTimesheetRequest.where(:user_id => User.current.id)
                                            .where('to_date < ?', @current_from).recent.first
  end

  def punch_create
    start_at = parse_time(params[:punch].to_h['start_time'])
    end_at = parse_time(params[:punch].to_h['end_time'])
    if start_at.nil? || end_at.nil? || end_at <= start_at
      flash[:error] = l(:error_wk_attendance_bad_punch)
      redirect_to action: 'index'
      return
    end
    punch = WkAttendance.new(:user_id => User.current.id, :start_time => start_at, :end_time => end_at,
                             :hours => ((end_at - start_at) / 3600.0).round(2))
    if punch.save
      flash[:notice] = l(:notice_successful_update)
    else
      flash[:error] = punch.errors.full_messages.join('<br>')
    end
    redirect_to action: 'index'
  end

  def clock_in
    if open_punch.nil?
      punch = WkAttendance.new(:user_id => User.current.id, :start_time => Time.zone.now)
      if punch.save
        flash[:notice] = l(:notice_wk_clocked_in)
      else
        flash[:error] = punch.errors.full_messages.join('<br>')
      end
    end
    redirect_to_back
  end

  def clock_out
    punch = open_punch
    if punch.present?
      now = Time.zone.now
      punch.update(:end_time => now, :hours => ((now - punch.start_time) / 3600.0).round(2))
      flash[:notice] = l(:notice_wk_clocked_out)
    end
    redirect_to_back
  end

  def corrections
    @corrections = WkAttendanceCorrection.where(:user_id => User.current.id).order(:work_on => :desc, :id => :desc).limit(100).to_a
    @punches = WkAttendance.where(:user_id => User.current.id).order(:start_time => :desc).limit(30).to_a
    @work_on = parse_date(params[:work_on])
  end

  def correction_create
    attrs = params[:correction] || {}
    work_on = parse_date(attrs[:work_on])
    if work_on.nil?
      flash[:error] = l(:error_wk_attendance_bad_punch)
      redirect_to action: 'corrections'
      return
    end
    clock_in = parse_time(attrs[:clock_in])
    clock_out = parse_time(attrs[:clock_out])
    if clock_in.nil? && attrs[:start].present?
      clock_in = parse_date_time("#{work_on} #{attrs[:start]}")
    end
    if clock_out.nil? && attrs[:end].present?
      clock_out = parse_date_time("#{work_on} #{attrs[:end]}")
      clock_out += 1.day if clock_in.present? && clock_out.present? && clock_out <= clock_in
    end
    correction = WkAttendanceCorrection.new(:user_id => User.current.id, :work_on => work_on,
                                            :clock_in => clock_in, :clock_out => clock_out,
                                            :correction_kind => attrs[:correction_kind].presence || 'add',
                                            :hours => attrs[:hours].to_s.tr(',', '.').presence,
                                            :reason => attrs[:reason], :state => 'pending')
    if correction.save
      flash[:notice] = l(:notice_wk_attendance_correction_requested)
    else
      flash[:error] = correction.errors.full_messages.join('<br>')
    end
    redirect_to action: 'corrections'
  end

  private

  def open_punch
    WkAttendance.where(:user_id => User.current.id, :end_time => nil).order(:start_time => :desc).first
  end

  def redirect_to_back
    back = params[:back_url].to_s
    if back.start_with?('/') && !back.start_with?('//')
      redirect_to back
    else
      redirect_to :action => 'index'
    end
  end

  def parse_date(value)
    return nil if value.blank?
    Date.parse(value.to_s)
  rescue ArgumentError
    nil
  end

  def parse_time(value)
    return nil if value.blank?
    Time.zone.parse(value.to_s)
  rescue ArgumentError
    nil
  end

  def fmt_hours(value)
    total = (value.to_f * 60).round
    sign = total < 0 ? '-' : ''
    total = total.abs
    "#{sign}#{total / 60}:#{(total % 60).to_s.rjust(2, '0')}"
  end

  def parse_date_time(value)
    parse_time(value)
  end
end
