class WkplannerController < WkbaseController
  menu_item :wkattendance
  include WktimeHelper

  VIEWS = %w[day week month].freeze
  SCOPES = %w[all me].freeze
  METRICS = %w[availability spent].freeze

  before_action :require_login
  before_action :check_planner_perm

  def index
    load_planner
    respond_to do |format|
      format.html
      format.csv { send_planner_csv(grid_csv, "resource_planner_#{@from}_#{@to}") }
    end
  end

  # Creates or updates a booking. A conflict with another booking or with the
  # day capacity is shown again with an "Override and save" button instead of
  # being written.
  def booking_save
    attrs = params[:booking].is_a?(ActionController::Parameters) ? params[:booking].to_unsafe_h : {}
    target_user = User.find_by(:id => attrs[:user_id].presence || User.current.id)
    if target_user.nil? || !can_book_for?(target_user)
      flash[:error] = l(:notice_not_authorized)
      redirect_to action: 'index'
      return
    end
    booking = params[:id].present? ? WkResourceBooking.find_by(:id => params[:id]) : WkResourceBooking.new
    if booking.nil? || (params[:id].present? && !can_book_for?(booking.user))
      render_403
      return
    end
    apply_booking_attrs(booking, attrs, target_user)

    conflicts = booking.valid? ? WkPlannerCapacity.conflicts_for(booking) : []
    if conflicts.any? && params[:override_conflict].to_s != '1'
      @conflict_booking = booking
      @conflicts = conflicts
      load_planner
      render :index
      return
    end

    if booking.save
      flash[:notice] = l(:notice_successful_update)
      redirect_to planner_index_params.merge(:date => booking.start_at.to_date.to_s)
    else
      @conflict_booking = booking
      @conflicts = []
      @booking_errors = booking.errors.full_messages
      load_planner
      render :index
    end
  end

  # Capacity Planning: KPI totals and the per-employee table for a date range.
  def capacity
    @from, @to = range_bounds
    load_scope
    @summary = WkPlannerCapacity.summary(@from, @to, @filters)
    @rows = @summary[:rows].map { |row| row.merge(:user => @user_names[row[:user_id]]) }
    respond_to do |format|
      format.html
      format.csv { send_planner_csv(capacity_csv, "capacity_#{@from}_#{@to}") }
    end
  end

  # Forecast: 30 / 60 / 90 / 180 day cards plus the per-employee monthly table.
  def forecast
    @date = parse_date(params[:date]) || Date.current
    load_scope
    @windows = [30, 60, 90, 180].map { |days| WkPlannerCapacity.interval_summary(@date, days, @filters) }
    @months = (0..2).map { |offset| base = @date.beginning_of_month >> offset; [base.year, base.month] }
    @monthly = WkPlannerCapacity.monthly_percent(@months, @filters)
    ninety_from = @date
    ninety_to = @date + 89
    list = WkPlannerCapacity.entries(ninety_from, ninety_to, @filters)
    @shortage = {}
    @users.each do |user|
      row = WkPlannerCapacity.capacity_row(user.id, ninety_from, ninety_to, list)
      @shortage[user.id] = row[:shortage_days]
    end
    respond_to do |format|
      format.html
      format.csv { send_planner_csv(forecast_csv, "forecast_#{@date}") }
    end
  end

  # Balancing: advisory suggestions for the overbooked people of the range.
  def balancing
    @from, @to = range_bounds
    load_scope
    @suggestions = WkPlannerCapacity.balancing_suggestions(@from, @to, @filters)
    @can_apply = canManagePlannerBookings
    respond_to do |format|
      format.html
      format.csv { send_planner_csv(balancing_csv, "balancing_#{@from}_#{@to}") }
    end
  end

  # Applies one balancing suggestion: reassign the booking to a colleague or
  # move it to a later day. Only persisted bookings can be changed.
  def balancing_apply
    booking = WkResourceBooking.find_by(:id => params[:booking_id])
    if booking.nil? || !can_book_for?(booking.user)
      render_403
      return
    end
    kind = params[:kind].to_s
    moved = false
    hours = params[:hours].to_f
    day = parse_date(params[:date]) || booking.start_at.to_date
    if kind == 'reassign'
      target = User.active.find_by(:id => params[:to_user_id])
      if target.nil?
        flash[:error] = l(:error_wk_planner_balancing_failed)
      elsif !planner_day_has_room?(target.id, day, hours)
        flash[:error] = l(:error_wk_planner_target_full, :name => target.name, :date => day.to_s)
      else
        booking.user_id = target.id
        moved = true
      end
    elsif kind == 'delay'
      new_date = parse_date(params[:to_date])
      if new_date.nil?
        flash[:error] = l(:error_wk_planner_balancing_failed)
      elsif !planner_day_has_room?(booking.user_id, new_date, hours)
        flash[:error] = l(:error_wk_planner_target_full, :name => booking.user.name, :date => new_date.to_s)
      else
        shift = (new_date - booking.start_at.to_date).to_i
        booking.start_at = booking.start_at + shift.days
        booking.end_at = booking.end_at + shift.days
        moved = true
      end
    end
    if moved && booking.save
      flash[:notice] = l(:notice_successful_update)
    elsif flash[:error].blank?
      flash[:error] = l(:error_wk_planner_balancing_failed)
    end
    redirect_to action: 'balancing', start: params[:start].presence, end: params[:end].presence,
                                project_id: params[:project_id].presence, group_id: params[:group_id].presence,
                                user_id: params[:user_id].presence
  end

  # Dashboard: the widgets the current user has chosen (or the defaults).
  def dashboard
    @from, @to = range_bounds
    load_scope
    @widget_keys = WkPlannerDashboardWidget.for_user(User.current.id)
    @available_widgets = WkPlannerDashboardWidget::WIDGET_KEYS - @widget_keys
    @widget_data = build_widget_data(@widget_keys)
    respond_to do |format|
      format.html
      format.csv { send_planner_csv(dashboard_csv, "planner_dashboard_#{@from}_#{@to}") }
    end
  end

  # Adds a widget to the current user's dashboard.
  def widget_add
    key = params[:widget_key].to_s
    if WkPlannerDashboardWidget::WIDGET_KEYS.include?(key)
      keys = WkPlannerDashboardWidget.for_user(User.current.id)
      keys << key unless keys.include?(key)
      WkPlannerDashboardWidget.replace_for(User.current.id, keys)
      flash[:notice] = l(:notice_successful_update)
    else
      flash[:error] = l(:error_wk_planner_widget_unknown)
    end
    redirect_to_dashboard
  end

  # Removes a widget from the current user's dashboard. The last widget is
  # kept: an empty selection would fall back to the default widgets again.
  def widget_remove
    keys = WkPlannerDashboardWidget.for_user(User.current.id)
    if keys.size <= 1
      flash[:error] = l(:error_wk_planner_widget_last)
    else
      WkPlannerDashboardWidget.replace_for(User.current.id, keys - [params[:key].to_s])
      flash[:notice] = l(:notice_successful_update)
    end
    redirect_to_dashboard
  end

  # Moves a widget one slot up or down.
  def widget_move
    keys = WkPlannerDashboardWidget.for_user(User.current.id)
    key = params[:key].to_s
    index = keys.index(key)
    if index.present?
      target = params[:direction].to_s == 'up' ? index - 1 : index + 1
      if target >= 0 && target < keys.size
        keys[index], keys[target] = keys[target], keys[index]
        WkPlannerDashboardWidget.replace_for(User.current.id, keys)
      end
    end
    redirect_to_dashboard
  end

  def booking_destroy
    booking = WkResourceBooking.find_by(:id => params[:id])
    if booking.nil? || !can_book_for?(booking.user)
      render_403
      return
    end
    booking.destroy
    flash[:notice] = l(:notice_successful_delete)
    redirect_to planner_index_params
  end

  private

  # Shared by the capacity and forecast pages: filter selects and the filter
  # hash the calculator expects.
  def load_scope
    @project_id = params[:project_id].presence
    @user_id = params[:user_id].presence
    @group_id = params[:group_id].presence
    @projects = Project.active.order(:name).to_a
    @groups = Group.order(:lastname).to_a
    @users = visible_planner_users
    @user_names = @users.map { |u| [u.id, u.name] }.to_h
    @filters = { :project_id => @project_id, :group_id => @group_id, :user_ids => @users.map(&:id) }
    @link_params = shared_link_params
  end

  def visible_planner_users
    scope = User.active
    return scope.where(:id => User.current.id).to_a unless canManagePlannerBookings
    scope = scope.where(:id => @user_id.to_i) if @user_id.present?
    if @group_id.present?
      group = Group.find_by(:id => @group_id.to_i)
      ids = group.present? ? group.users.pluck(:id) : []
      scope = scope.where(:id => ids)
    end
    scope.order(:firstname, :lastname).to_a
  end

  def shared_link_params
    { :project_id => @project_id, :user_id => @user_id, :group_id => @group_id }.compact
  end

  # ---------- CSV exports ----------

  def send_planner_csv(payload, basename)
    send_data(csv_export(payload), :type => 'text/csv; header=present', :filename => "#{basename}.csv")
  end

  # One row per employee and date with the booked hours of the grid.
  def grid_csv
    headers = { :employee => l(:label_employee) }
    @dates.each_with_index { |date, index| headers["d#{index}"] = date.to_s }
    data = @users.map do |user|
      row = { :employee => user.name }
      @dates.each_with_index { |date, index| row["d#{index}"] = @grid[user.id][date][:booked] }
      row
    end
    { :headers => headers, :data => data }
  end

  # One row per employee with the capacity planning numbers.
  def capacity_csv
    headers = { :employee => l(:label_employee), :available => l(:label_wk_planner_available),
                :planned => l(:label_wk_planner_planned), :remaining => l(:label_wk_planner_remaining),
                :utilization => l(:label_wk_planner_utilization), :overtime => l(:label_wk_planner_overtime),
                :idle => l(:label_wk_planner_idle), :shortage_days => l(:label_wk_planner_shortage_days) }
    data = @rows.map do |row|
      { :employee => row[:user].to_s, :available => row[:available], :planned => row[:planned],
        :remaining => row[:remaining], :utilization => row[:utilization], :overtime => row[:overtime],
        :idle => row[:idle], :shortage_days => row[:shortage_days] }
    end
    { :headers => headers, :data => data }
  end

  # One row per employee with the utilisation of each forecast month.
  def forecast_csv
    headers = { :employee => l(:label_employee) }
    @months.each_with_index do |(year, month), index|
      headers["m#{index}"] = l(:label_wk_planner_month_header, :month => Date.new(year, month, 1).strftime('%b %Y'))
    end
    headers[:shortage_days] = l(:label_wk_planner_shortage_days_90)
    data = @users.map do |user|
      row = { :employee => user.name }
      @months.each_with_index do |(year, month), index|
        cell = (@monthly[user.id] || []).detect { |c| c[:year] == year && c[:month] == month }
        row["m#{index}"] = cell.present? ? cell[:utilization] : 0.0
      end
      row[:shortage_days] = @shortage[user.id]
      row
    end
    { :headers => headers, :data => data }
  end

  # One row per balancing suggestion.
  def balancing_csv
    headers = { :kind => l(:label_wk_planner_kind), :employee => l(:label_employee),
                :target => l(:label_wk_planner_target), :title => l(:field_wk_document_title),
                :date => l(:label_wk_planner_start_date), :hours => l(:label_wk_planner_planned) }
    data = @suggestions.map do |suggestion|
      target = suggestion[:kind] == 'reassign' ? @user_names[suggestion[:to_user_id]].to_s : suggestion[:to_date].to_s
      { :kind => suggestion[:kind], :employee => @user_names[suggestion[:user_id]].to_s, :target => target,
        :title => suggestion[:title].to_s, :date => suggestion[:date].to_s, :hours => suggestion[:hours] }
    end
    { :headers => headers, :data => data }
  end

  # One row per employee with the numbers behind the dashboard widgets.
  def dashboard_csv
    headers = { :employee => l(:label_employee), :available => l(:label_wk_planner_available),
                :planned => l(:label_wk_planner_planned), :remaining => l(:label_wk_planner_remaining),
                :utilization => l(:label_wk_planner_utilization),
                :shortage_days => l(:label_wk_planner_shortage_days) }
    data = WkPlannerCapacity.summary(@from, @to, @filters)[:rows].map do |row|
      { :employee => @user_names[row[:user_id]].to_s, :available => row[:available], :planned => row[:planned],
        :remaining => row[:remaining], :utilization => row[:utilization], :shortage_days => row[:shortage_days] }
    end
    { :headers => headers, :data => data }
  end

  # A balancing suggestion is advisory: the day is re-checked when it is applied,
  # so a colleague who filled up since the page loaded is refused instead of
  # being overbooked.
  def planner_day_has_room?(user_id, date, hours)
    return false if date.nil?
    capacity = WkPlannerCapacity.day_capacity(user_id, date)
    return false if capacity <= 0
    return true if hours <= 0
    booked = WkPlannerCapacity.booked_hours(user_id, date)
    (capacity - booked) >= (hours - 0.001)
  end

  # Keeps the grid filters when a booking is saved or deleted.
  def planner_index_params
    { :action => 'index', :date => params[:date].presence, :view => params[:view].presence,
      :scope => params[:scope].presence, :metric => params[:metric].presence,
      :project_id => params[:project_id].presence, :user_id => params[:user_id].presence,
      :group_id => params[:group_id].presence, :item_type => params[:item_type].presence,
      :q => params[:q].presence }.compact
  end

  # The range of the range based screens. start/end are the canonical names;
  # from/to are still accepted for older links, then the date anchor, then the
  # current month.
  def range_bounds
    month_bounds(params[:start].presence || params[:from].presence,
                 params[:end].presence || params[:to].presence,
                 parse_date(params[:date]))
  end

  # Month bounds for the range based screens: explicit from/to win, then the
  # date anchor, then the current month.
  def month_bounds(from_value, to_value, date_value)
    from = parse_date(from_value) || (date_value || Date.current).beginning_of_month
    to = parse_date(to_value) || from.end_of_month
    to < from ? [from, from] : [from, to]
  end

  def redirect_to_dashboard
    redirect_to action: 'dashboard', start: params[:start].presence, end: params[:end].presence,
                                project_id: params[:project_id].presence, group_id: params[:group_id].presence,
                                user_id: params[:user_id].presence
  end

  def build_widget_data(keys)
    data = {}
    # Four of the widgets read the same summary, so it is computed once.
    summary = nil
    load_summary = lambda { summary ||= WkPlannerCapacity.summary(@from, @to, @filters) }
    keys.each do |key|
      data[key] =
        case key
        when 'team_capacity'
          load_summary.call
        when 'overbooked_resources'
          WkPlannerCapacity.overbooked_resources(@from, @to, @filters, load_summary.call[:rows])
        when 'resource_utilization'
          load_summary.call[:rows].sort_by { |row| -row[:utilization] }
        when 'upcoming_leave'
          WkPlannerCapacity.upcoming_leave(@from, @to, @filters)
        when 'workload_trend'
          WkPlannerCapacity.weekly_trend(@from, @to, @filters)
        when 'resource_forecast'
          [30, 60, 90].map { |days| WkPlannerCapacity.interval_summary(@from, days, @filters) }
        when 'project_allocation'
          WkPlannerCapacity.project_allocation(@from, @to, @filters)
        when 'utilization_heatmap'
          WkPlannerCapacity.heatmap(@from, @to, @filters)
        when 'unassigned_capacity'
          WkPlannerCapacity.unassigned_capacity(@from, @to, @filters, load_summary.call[:rows])
        when 'booking_summary'
          WkPlannerCapacity.booking_summary(@from, @to, @filters)
        when 'expiring_allocations'
          WkPlannerCapacity.expiring_allocations(@from, @to, @filters)
        end
    end
    data
  end

  def check_planner_perm
    render_403 unless canUseResourcePlanner
  end

  # Managers may book for anybody; everybody else only for themselves.
  def can_book_for?(user)
    return true if user.present? && user.id == User.current.id
    canManagePlannerBookings
  end

  def canManagePlannerBookings
    validateERPPermission('A_PLANNER') || validateERPPermission('A_EMP') || validateERPPermission('A_ATTEND')
  end

  def load_planner
    @view = VIEWS.include?(params[:view].to_s) ? params[:view].to_s : 'week'
    @scope = SCOPES.include?(params[:scope].to_s) ? params[:scope].to_s : 'all'
    @metric = METRICS.include?(params[:metric].to_s) ? params[:metric].to_s : 'availability'
    @date = parse_date(params[:date]) || Date.current
    if params[:month].present?
      month_date = parse_date("#{params[:month]}-01")
      if month_date.present?
        @view = 'month'
        @date = month_date
      end
    end
    @from, @to = period_for(@view, @date)
    @dates = (@from..@to).to_a
    @prev_date = shift_date(@view, @date, -1)
    @next_date = shift_date(@view, @date, 1)

    @project_id = params[:project_id].presence
    @user_id = params[:user_id].presence
    @group_id = params[:group_id].presence
    @item_type = params[:item_type].presence
    @q = params[:q].presence
    @date_from = parse_date(params[:start])
    @date_to = parse_date(params[:due])

    @projects = Project.active.order(:name).to_a
    @groups = Group.order(:lastname).to_a
    @users = planner_users
    if params[:department_id].present?
      ids = WkUser.where(:department_id => params[:department_id]).pluck(:user_id)
      @users = @users.select { |u| ids.include?(u.id) }
    end
    @day_names = I18n.t('date.abbr_day_names')

    filters = { :project_id => @project_id, :group_id => @group_id,
                :item_type => @item_type, :q => @q, :user_ids => @users.map(&:id) }
    @entries = WkPlannerCapacity.entries(@from, @to, filters)
    if @date_from || @date_to
      @entries = @entries.select do |e|
        (e.start_at.blank? || @date_to.nil? || e.start_at.to_date <= @date_to) &&
          (e.end_at.blank? || @date_from.nil? || e.end_at.to_date >= @date_from)
      end
    end
    @spent = @metric == 'spent' ? spent_entries(@users.map(&:id)) : []
    @grid = build_grid

    @link_params = { :date => @date.to_s, :view => @view, :scope => @scope, :metric => @metric,
                     :project_id => @project_id, :user_id => @user_id, :group_id => @group_id,
                     :item_type => @item_type, :q => @q,
                     :start => @date_from&.to_s, :due => @date_to&.to_s }.compact
    @item_types = WkPlannerCapacity::ITEM_TYPES
    @can_edit_bookings = canManagePlannerBookings
    @issue_options = Issue.visible(User.current).order(:id => :desc).limit(200).pluck(:subject, :id)
    @booking_form = @conflict_booking || WkResourceBooking.new(
      :user_id => @users.any? { |u| u.id == User.current.id } ? User.current.id : @users.first&.id,
      :item_type => 'meeting',
      :start_at => @date.beginning_of_day + 9.hours,
      :end_at => @date.beginning_of_day + 10.hours
    )
    @conflicts ||= []
    @booking_errors ||= []
  end

  def planner_users
    return User.active.where(:id => User.current.id).to_a if @scope == 'me'
    visible_planner_users
  end

  def period_for(view, date)
    case view
    when 'day'
      [date, date]
    when 'month'
      [date.beginning_of_month, date.end_of_month]
    else
      monday = date - (date.cwday - 1)
      [monday, monday + 6]
    end
  end

  def shift_date(view, date, direction)
    case view
    when 'day' then date + direction
    when 'month' then date >> direction
    else date + (7 * direction)
    end
  end

  def spent_entries(user_ids)
    TimeEntry.includes(:issue, :activity).where(:user_id => user_ids, :spent_on => @from..@to).order(:spent_on, :id).to_a
  end

  def build_grid
    grid = {}
    @users.each do |user|
      grid[user.id] = {}
      @dates.each do |date|
        capacity = WkPlannerCapacity.day_capacity(user.id, date)
        if @metric == 'spent'
          entries = @spent.select { |t| t.user_id == user.id && t.spent_on.to_date == date }
          booked = entries.sum { |t| t.hours.to_f }.round(2)
          chips = entries.map do |t|
            { :title => (t.issue.present? ? "##{t.issue.id} #{t.issue.subject}" : t.comments.to_s),
              :time => t.hours.to_f.round(2).to_s + ' h',
              :item_type => 'issue', :key => "spent:#{t.id}" }
          end
        else
          entries = @entries.select { |e| e.user_id == user.id && date >= e.start_at.to_date && date <= e.end_at.to_date }
          booked = entries.sum { |e| WkPlannerCapacity.hours_on(e, date) }.round(2)
          chips = entries.map { |e| chip_for(e, date) }
        end
        band = capacity <= 0 ? 'off' : WkPlannerCapacity.band(booked / capacity * 100.0)
        grid[user.id][date] = { :capacity => capacity, :booked => booked, :band => band, :chips => chips }
      end
    end
    grid
  end

  def chip_for(entry, date)
    time = nil
    if %w[meeting support issue training other].include?(entry.item_type)
      from = [entry.start_at, date.beginning_of_day].max
      to = [entry.end_at, date.end_of_day].min
      time = "#{from.strftime('%H:%M')}–#{to.strftime('%H:%M')}" if to > from
    end
    { :title => entry.title.to_s, :time => time, :item_type => entry.item_type,
      :key => entry.key, :user_id => entry.user_id,
      :booking_id => (entry.source == 'booking' ? entry.reference_id : nil) }
  end

  def apply_booking_attrs(booking, attrs, target_user)
    booking.item_type = WkResourceBooking::ITEM_TYPES.include?(attrs[:item_type].to_s) ? attrs[:item_type].to_s : 'meeting'
    booking.title = attrs[:title].to_s.strip
    booking.user_id = target_user.id
    booking.project_id = attrs[:project_id].presence
    booking.issue_id = attrs[:issue_id].presence
    if booking.title.empty? && booking.issue_id.present?
      booking.title = Issue.where(:id => booking.issue_id).pluck(:subject).first.to_s
    end
    booking.start_at = parse_time(attrs[:start_at])
    booking.end_at = parse_time(attrs[:end_at])
    booking.note = attrs[:note]
    booking.created_by_user_id ||= User.current.id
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
end
