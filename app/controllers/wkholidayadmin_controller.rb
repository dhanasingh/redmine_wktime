class WkholidayadminController < WkbaseController
  menu_item :wkattendance
  include WktimeHelper
  helper WkpublicholidayHelper

  before_action :require_login
  before_action :check_holiday_admin_perm
  before_action :load_lookups, :only => [:assignments, :overrides, :selections, :work_calendars]

  def assignments
    @assignments = WkHolidayAssignment.includes(:holiday_calendar).order(:id).to_a
  end

  def assignment_save
    attrs = params[:assignment] || {}
    calendar = WkHolidayCalendar.find_by(:id => attrs[:holiday_calendar_id])
    kind = attrs[:target_kind].presence || 'global'
    if calendar.nil? || !WkHolidayAssignment::TARGET_KINDS.include?(kind)
      flash[:error] = l(:notice_not_authorized)
      redirect_to action: 'assignments'
      return
    end
    assignment = params[:id].present? ? WkHolidayAssignment.find_by(:id => params[:id]) : WkHolidayAssignment.new
    if assignment.nil?
      render_403
      return
    end
    assignment.holiday_calendar_id = calendar.id
    assignment.target_kind = kind
    assignment.target_id = kind == 'employment_type' || kind == 'global' ? nil : attrs[:target_id].presence
    assignment.target_value = kind == 'employment_type' ? attrs[:target_value].presence : nil
    assignment.active = attrs[:active].to_s != '0'
    assignment.created_by_user_id ||= User.current.id
    if assignment.save
      flash[:notice] = l(:notice_successful_update)
    else
      flash[:error] = assignment.errors.full_messages.join('<br>')
    end
    redirect_to action: 'assignments'
  end

  def assignment_destroy
    WkHolidayAssignment.find_by(:id => params[:id])&.destroy
    flash[:notice] = l(:notice_successful_delete)
    redirect_to action: 'assignments'
  end

  def overrides
    @overrides = WkHolidayOverride.includes(:user).order(:override_date => :desc, :id => :desc).limit(500).to_a
  end

  def override_save
    attrs = params[:override] || {}
    user = User.find_by(:id => attrs[:user_id])
    date = parse_date(attrs[:override_date])
    state = attrs[:state].presence || 'holiday'
    if user.nil? || date.nil? || !WkHolidayOverride::STATES.include?(state)
      flash[:error] = l(:notice_not_authorized)
      redirect_to action: 'overrides'
      return
    end
    override = WkHolidayOverride.find_or_initialize_by(:user_id => user.id, :override_date => date)
    override.state = state
    override.note = attrs[:note]
    override.created_by_user_id ||= User.current.id
    if override.save
      flash[:notice] = l(:notice_successful_update)
    else
      flash[:error] = override.errors.full_messages.join('<br>')
    end
    redirect_to action: 'overrides'
  end

  def override_destroy
    WkHolidayOverride.find_by(:id => params[:id])&.destroy
    flash[:notice] = l(:notice_successful_delete)
    redirect_to action: 'overrides'
  end

  def selections
    @year = params[:year].present? ? params[:year].to_i : Date.current.year
    @selections = WkHolidaySelection.includes(:user).where(:year => @year).order(:user_id).to_a
    @optional_holidays = WkPublicHoliday.where(:is_optional => true,
                                               :holiday_date => Date.new(@year, 1, 1)..Date.new(@year, 12, 31)).order(:holiday_date).to_a
  end

  def selection_save
    attrs = params[:selection] || {}
    user = User.find_by(:id => attrs[:user_id])
    holiday = WkPublicHoliday.find_by(:id => attrs[:holiday_id])
    state = attrs[:state].presence || 'selected'
    if user.nil? || holiday.nil? || !WkHolidaySelection::STATES.include?(state)
      flash[:error] = l(:notice_not_authorized)
      redirect_to action: 'selections'
      return
    end
    selection = WkHolidaySelection.find_or_initialize_by(:user_id => user.id, :holiday_id => holiday.id,
                                                         :year => holiday.holiday_date.year)
    selection.state = state
    selection.note = attrs[:note]
    selection.created_by_user_id ||= User.current.id
    if selection.save
      flash[:notice] = l(:notice_successful_update)
    else
      flash[:error] = selection.errors.full_messages.join('<br>')
    end
    redirect_to action: 'selections', year: holiday.holiday_date.year
  end

  def selection_destroy
    selection = WkHolidaySelection.find_by(:id => params[:id])
    year = selection&.year
    selection&.destroy
    flash[:notice] = l(:notice_successful_delete)
    redirect_to action: 'selections', year: year
  end

  def work_calendars
    @rows = WkEmployeeWorkCalendar.includes(:user, :leave_calendar).order(:user_id).limit(500).to_a
  end

  def work_calendar_save
    attrs = params[:work_calendar] || {}
    user = User.find_by(:id => attrs[:user_id])
    calendar = WkLeaveCalendar.find_by(:id => attrs[:leave_calendar_id])
    if user.nil? || calendar.nil?
      flash[:error] = l(:notice_not_authorized)
      redirect_to action: 'work_calendars'
      return
    end
    entry = WkEmployeeWorkCalendar.find_or_initialize_by(:user_id => user.id, :leave_calendar_id => calendar.id,
                                                         :effective_from => parse_date(attrs[:effective_from]))
    entry.effective_to = parse_date(attrs[:effective_to])
    entry.created_by_user_id ||= User.current.id
    if entry.save
      flash[:notice] = l(:notice_successful_update)
    else
      flash[:error] = entry.errors.full_messages.join('<br>')
    end
    redirect_to action: 'work_calendars'
  end

  def work_calendar_destroy
    WkEmployeeWorkCalendar.find_by(:id => params[:id])&.destroy
    flash[:notice] = l(:notice_successful_delete)
    redirect_to action: 'work_calendars'
  end

  # Holiday setup overview: the entry page of the scraped "Holiday setup" area.
  def index
    @calendar_count = WkHolidayCalendar.count
    @holiday_count = WkPublicHoliday.count
    @group_count = WkHolidayGroup.count
    @approval_count = WkHolidayApproval.pending.count
    @recalculation_count = WkHolidayRecalculation.pending.count
    @change_count = WkHolidayChangeLog.count
    @calendars = WkHolidayCalendar.order(:year, :name).to_a
    @upcoming = WkPublicHoliday.where(:holiday_date => Date.current..(Date.current + 59)).order(:holiday_date).to_a
    @active_calendar_count = @calendars.count { |c| c.active }
    @year_holiday_count = WkPublicHoliday.where(:holiday_date => Date.current.beginning_of_year..Date.current.end_of_year).count
    @failed_count = WkHolidayChangeLog.where(:status => 'failed').count
    holiday_counts = WkPublicHoliday.where.not(:calendar_id => nil).group(:calendar_id).count
    assignment_counts = WkHolidayAssignment.group(:holiday_calendar_id).count
    @calendar_rows = @calendars.map do |c|
      { :calendar => c, :holiday_count => holiday_counts[c.id].to_i,
        :assignment_count => assignment_counts[c.id].to_i }
    end
    @calendar_names = @calendars.index_by(&:id)
    @categories = WkHolidayCategory.all.index_by(&:id)
  end

  def groups
    @groups = WkHolidayGroup.includes(:members).order(:name).to_a
  end

  def group_new
    @group = WkHolidayGroup.new
    @users = User.active.order(:firstname, :lastname).to_a
  end

  def group_edit
    @group = WkHolidayGroup.find_by(:id => params[:id])
    render_403 if @group.nil?
    @users = User.active.order(:firstname, :lastname).to_a
  end

  def group_save
    attrs = params[:group] || {}
    group = params[:id].present? ? WkHolidayGroup.find_by(:id => params[:id]) : WkHolidayGroup.new
    if group.nil?
      render_403
      return
    end
    group.name = attrs[:name].to_s.strip
    group.code = attrs[:code].to_s.strip
    group.description = attrs[:description]
    group.active = attrs[:active].to_s != '0'
    group.created_by_user_id ||= User.current.id
    if group.save
      WkHrAuditLog.record!('holiday.group_saved', nil, { :group => group.code })
      flash[:notice] = l(:notice_successful_update)
      redirect_to action: 'groups'
    else
      flash[:error] = group.errors.full_messages.join('<br>')
      @group = group
      render :group_new
    end
  end

  def group_destroy
    WkHolidayGroup.find_by(:id => params[:id])&.destroy
    flash[:notice] = l(:notice_successful_delete)
    redirect_to action: 'groups'
  end

  def member_save
    attrs = params[:member] || {}
    group = WkHolidayGroup.find_by(:id => attrs[:holiday_group_id].presence || params[:group_id])
    user = User.find_by(:id => attrs[:user_id])
    if group.nil? || user.nil?
      flash[:error] = l(:notice_not_authorized)
      redirect_to action: 'groups'
      return
    end
    member = WkHolidayGroupMember.find_or_initialize_by(:holiday_group_id => group.id, :user_id => user.id)
    member.start_date = parse_date(attrs[:start_date])
    member.end_date = parse_date(attrs[:end_date])
    member.save
    flash[:notice] = l(:notice_successful_update)
    redirect_to action: 'groups'
  end

  def member_destroy
    WkHolidayGroupMember.find_by(:id => params[:id])&.destroy
    flash[:notice] = l(:notice_successful_delete)
    redirect_to action: 'groups'
  end

  def approvals
    @status = params[:status].presence || 'pending'
    @approvals = WkHolidayApproval.includes(:requested_by, :holiday_calendar)
                                   .where(:status => WkHolidayApproval::STATUSES.include?(@status) ? @status : 'pending')
                                   .order(:created_at => :asc).to_a
  end

  def approval_decide
    approval = WkHolidayApproval.find_by(:id => params[:id])
    if approval.nil?
      render_403
      return
    end
    decision = params[:decision].to_s == 'reject' ? 'rejected' : 'approved'
    approval.decide(decision, User.current, params[:comment], params[:reason])
    WkHrAuditLog.record!('holiday.approval_' + decision, nil, { :approval => approval.id, :title => approval.title })
    flash[:notice] = l(:notice_successful_update)
    redirect_to action: 'approvals'
  end

  def changes
    @status = params[:status].presence
    scope = WkHolidayChangeLog.includes(:user, :holiday_calendar).recent
    scope = scope.where(:status => @status) if @status.present? && WkHolidayChangeLog::STATUSES.include?(@status)
    @changes = scope.limit(200).to_a
  end

  def recalculations
    @pending = WkHolidayRecalculation.pending.includes(:user).order(:holiday_date).to_a
    @decided = WkHolidayRecalculation.recent_decisions.to_a
  end

  def recalculation_decide
    entry = WkHolidayRecalculation.find_by(:id => params[:id])
    if entry.nil?
      render_403
      return
    end
    status = params[:decision].to_s == 'dismiss' ? 'dismissed' : 'applied'
    entry.update(:status => status, :decided_by_user_id => User.current.id, :decided_at => Time.current)
    WkHrAuditLog.record!('holiday.recalculation_' + status, entry.user, { :recalculation => entry.id })
    flash[:notice] = l(:notice_successful_update)
    redirect_to action: 'recalculations'
  end

  def employees
    @users = User.active.order(:firstname, :lastname).to_a
  end

  # One person's holiday settings: the calendars that match, the overrides.
  def employee_settings
    @user = User.find_by(:id => params[:user_id])
    if @user.nil?
      render_403
      return
    end
    @assignments = WkHolidayAssignment.where(:active => true).includes(:holiday_calendar).order(:id).to_a
    @overrides = WkHolidayOverride.where(:user_id => @user.id).order(:override_date => :desc).to_a
    @occurrences = WkHolidayOccurrence.order(:year, :start_on).to_a
    @work_calendars = WkLeaveCalendar.where(:active => true).order(:name).to_a
    @work_calendar = WkEmployeeWorkCalendar.where(:user_id => @user.id).order(:effective_from => :desc).first
    @groups = WkHolidayGroup.order(:name).to_a
    @wk_user = WkUser.find_by(:user_id => @user.id)
    @department = @wk_user.present? ? WkCrmEnumeration.where(:id => @wk_user.department_id).first : nil
    @location = @wk_user.present? ? WkLocation.where(:id => @wk_user.location_id).first : nil
    @resolved_dates = [Date.current, Date.current + 1.year].map { |d| d }
  end

  # The holidays of one calendar year, as the scraped "Holiday calendars" list.
  def holidays
    @year = params[:year].present? ? params[:year].to_i : Date.current.year
    @calendars = WkHolidayCalendar.where(:year => @year).order(:name).to_a
    scope = WkPublicHoliday.where(:holiday_date => Date.new(@year, 1, 1)..Date.new(@year, 12, 31)).order(:holiday_date).to_a
    @holidays = scope
  end

  # One holiday group with its members, the calendars assigned to it and the
  # holidays that apply to this group only.
  def group_show
    @group = WkHolidayGroup.find_by(:id => params[:id])
    if @group.nil?
      render_404
      return
    end
    @members = @group.members.includes(:user).order(:id).to_a
    @group_assignments = WkHolidayAssignment.where(:target_kind => 'group', :target_id => @group.id, :active => true)
                                           .includes(:holiday_calendar).order(:id).to_a
    @group_holidays = WkPublicHoliday.all.select do |holiday|
      holiday.audience_group_ids.to_s.split(',').map(&:to_i).include?(@group.id)
    end
    @calendars = WkHolidayCalendar.order(:name).to_a
    @users = User.active.order(:firstname, :lastname).to_a
  end

  # Adds one person to the group.
  def member_add
    group = WkHolidayGroup.find_by(:id => params[:id])
    if group.nil?
      render_404
      return
    end
    attrs = params[:member] || {}
    user = User.find_by(:id => attrs[:employee_id].presence || attrs[:user_id])
    if user.nil?
      flash[:error] = l(:notice_not_authorized)
      redirect_to action: 'group_show', id: group.id
      return
    end
    member = WkHolidayGroupMember.find_or_initialize_by(:holiday_group_id => group.id, :user_id => user.id)
    member.start_date = parse_date(attrs[:effective_from]) || parse_date(attrs[:start_date]) || Date.current
    member.end_date = parse_date(attrs[:effective_to]) || parse_date(attrs[:end_date])
    if member.save
      flash[:notice] = l(:notice_successful_update)
    else
      flash[:error] = member.errors.full_messages.join('<br>')
    end
    redirect_to action: 'group_show', id: group.id
  end

  # Ends a membership on the chosen date.
  def member_end
    member = WkHolidayGroupMember.find_by(:id => params[:id])
    if member.nil?
      render_404
      return
    end
    member.update(:end_date => parse_date(params[:end_on]) || Date.current)
    flash[:notice] = l(:notice_successful_update)
    redirect_to action: 'group_show', id: member.holiday_group_id
  end

  # Assigns a holiday calendar to the group.
  def group_calendar_assign
    group = WkHolidayGroup.find_by(:id => params[:id])
    if group.nil?
      render_404
      return
    end
    attrs = params[:assignment] || {}
    calendar = WkHolidayCalendar.find_by(:id => attrs[:calendar_id])
    if calendar.nil?
      flash[:error] = l(:notice_not_authorized)
      redirect_to action: 'group_show', id: group.id
      return
    end
    assignment = WkHolidayAssignment.new
    assignment.holiday_calendar_id = calendar.id
    assignment.target_kind = 'group'
    assignment.target_id = group.id
    assignment.assignment_role = attrs[:assignment_role].presence || 'primary'
    assignment.effective_from = parse_date(attrs[:effective_from]) || Date.current
    assignment.effective_to = parse_date(attrs[:effective_to])
    assignment.active = true
    assignment.created_by_user_id = User.current.id
    if assignment.save
      flash[:notice] = l(:notice_successful_update)
    else
      flash[:error] = assignment.errors.full_messages.join('<br>')
    end
    redirect_to action: 'group_show', id: group.id
  end

  # One holiday occurrence: the date it falls on in the chosen year, whether
  # it repeats, the calendars of that year and whom it applies to.
  def occurrence
    occurrence = WkHolidayOccurrence.find_by(:id => params[:id])
    if occurrence.present?
      @occurrence = occurrence
      @holiday = WkPublicHoliday.find_by(:id => occurrence.holiday_id)
    else
      @holiday = WkPublicHoliday.find_by(:id => params[:id])
    end
    if @holiday.nil?
      render_404
      return
    end
    year = @occurrence.present? ? @occurrence.year.to_i : (params[:year].to_i > 0 ? params[:year].to_i : Date.current.year)
    @date = @occurrence.present? ? @occurrence.start_on : WkPublicHoliday.occurrence_in(@holiday, year)
    @end_on = @occurrence.present? ? @occurrence.end_on : @date
    @year = year
    @calendars = WkHolidayCalendar.where(:year => year).order(:name).to_a
    @calendar = @holiday.calendar || @calendars.first
    @location = @holiday.location
  end

  # One holiday across the years: its dates, weekday per year and details.
  def holiday_detail
    @holiday = WkPublicHoliday.find_by(:id => params[:id])
    if @holiday.nil?
      render_404
      return
    end
    base_year = @holiday.holiday_date.present? ? @holiday.holiday_date.year : Date.current.year
    @next_dates = (base_year..(base_year + 4)).map do |year|
      { :year => year, :date => WkPublicHoliday.occurrence_in(@holiday, year) }
    end
    @year_rows = @holiday.occurrences.order(:year, :start_on).to_a
    @calendars = WkHolidayCalendar.order(:name).to_a
  end

  # CSV export of the holidays of one calendar/year/status, as the import page
  # offers it. Also returns the columns the import template expects.
  def export
    calendar_id = params[:calendar_id].presence
    year = params[:year].present? ? params[:year].to_i : Date.current.year
    status = params[:status].presence
    scope = WkPublicHoliday.where(:holiday_date => Date.new(year, 1, 1)..Date.new(year, 12, 31)).order(:holiday_date, :id)
    scope = scope.where(:calendar_id => calendar_id) if calendar_id.present?
    scope = scope.where(:status => status) if status.present?
    calendars = WkHolidayCalendar.all.index_by(&:id)
    categories = WkHolidayCategory.all.index_by(&:id)
    columns = %w[calendar_code category_code name recurrence holiday_date days length status publish_at]
    lines = [columns.join(',')]
    scope.each do |holiday|
      lines << [calendars[holiday.calendar_id]&.code, categories[holiday.category_id]&.code,
                holiday.description, holiday.recurrence, holiday.holiday_date, holiday.days, holiday.length,
                holiday.status, holiday.publish_at].map { |v| holiday_csv_cell(v) }.join(',')
    end
    send_data(lines.join("\n") + "\n", :type => 'text/csv', :filename => "holidays-#{year}.csv")
  end

  # "Submit for approval": publishes the holiday now, or schedules it for the
  # given publish time.
  def holiday_publish
    holiday = WkPublicHoliday.find_by(:id => params[:id])
    if holiday.nil?
      render_404
      return
    end
    publish_at = params[:publish_at].present? ? (Time.zone.parse(params[:publish_at].to_s) rescue nil) : nil
    if publish_at.present? && publish_at > Time.current
      holiday.update(:status => 'scheduled', :publish_at => publish_at)
      WkHrAuditLog.record!('holiday.scheduled', nil, { :holiday => holiday.description, :publish_at => publish_at.to_s })
      flash[:notice] = l(:notice_wk_holiday_scheduled, :at => publish_at.strftime('%d/%m/%Y %H:%M'))
    else
      holiday.update(:status => 'published', :published_at => Time.current, :publish_at => Time.current)
      WkHrAuditLog.record!('holiday.published', nil, { :holiday => holiday.description })
      flash[:notice] = l(:notice_wk_holiday_published)
    end
    redirect_to action: 'holiday_detail', id: holiday.id
  end

  def holiday_new
    @calendar = WkHolidayCalendar.find_by(:id => params[:id].presence || params[:calendar_id])
    if @calendar.nil?
      render_404
      return
    end
    @holiday = WkPublicHoliday.new(:calendar_id => @calendar.id, :recurrence => 'once',
                                   :audience => 'everyone', :length => 'full', :days => 1)
    load_holiday_lookups
    render :holiday_form
  end

  def holiday_edit
    @holiday = WkPublicHoliday.find_by(:id => params[:id])
    if @holiday.nil?
      render_404
      return
    end
    @calendar = @holiday.calendar
    load_holiday_lookups
    render :holiday_form
  end

  def holiday_save
    attrs = params[:holiday] || {}
    if params[:id].present?
      holiday = WkPublicHoliday.find_by(:id => params[:id])
      if holiday.nil?
        render_404
        return
      end
    else
      calendar = WkHolidayCalendar.find_by(:id => params[:calendar_id])
      if calendar.nil?
        render_404
        return
      end
      holiday = WkPublicHoliday.new(:calendar_id => calendar.id)
    end
    start_on = parse_date(attrs[:start_on])
    end_on = parse_date(attrs[:end_on])
    holiday.description = attrs[:name].to_s
    holiday.category_id = attrs[:category_id].presence
    holiday.recurrence = WkPublicHoliday::RECURRENCES.include?(attrs[:recurrence].to_s) ? attrs[:recurrence].to_s : 'once'
    holiday.holiday_date = start_on || (holiday.calendar.present? ? Date.new(holiday.calendar.year.to_i, attrs[:month_no].presence.to_i > 0 ? attrs[:month_no].to_i : 1, attrs[:day_no].presence.to_i > 0 ? attrs[:day_no].to_i : 1) : nil)
    holiday.days = if start_on.present? && end_on.present?
                     ((end_on - start_on).to_i + 1)
                   else
                     attrs[:duration_days].presence || attrs[:days] || 1
                   end
    holiday.month = attrs[:month_no].presence || attrs[:nth_month_no]
    holiday.day_of_month = attrs[:day_no].presence
    holiday.day_rule = WkPublicHoliday::INVALID_DATE_RULES.include?(attrs[:invalid_date_policy].to_s) ? attrs[:invalid_date_policy].to_s : 'skip'
    holiday.which_week = attrs[:week_ordinal].presence
    holiday.weekday = attrs[:weekday_no].presence
    holiday.first_year = attrs[:valid_from_year].presence
    holiday.last_year = attrs[:valid_to_year].presence
    holiday.length = WkPublicHoliday::LENGTHS.include?(attrs[:portion].to_s) ? attrs[:portion].to_s : 'full'
    holiday.free_day_rule = WkPublicHoliday::FREE_DAY_RULES.include?(attrs[:observance].to_s) ? attrs[:observance].to_s : 'none'
    holiday.audience = attrs[:audience].to_s == 'selected' ? 'selected' : 'everyone'
    holiday.audience_department_ids = Array(attrs[:department_ids]).reject(&:blank?).join(',')
    holiday.audience_location_ids = Array(attrs[:location_ids]).reject(&:blank?).join(',')
    holiday.audience_employment_types = Array(attrs[:employment_types]).reject(&:blank?).join(',')
    holiday.audience_group_ids = Array(attrs[:group_ids]).reject(&:blank?).join(',')
    holiday.is_optional = holiday.category.present? && holiday.category.chosen_by_employees
    holiday.publish_at = attrs[:publish_at].presence
    holiday.status = holiday.publish_at.present? && holiday.publish_at.to_s > Time.current.to_s ? 'scheduled' : 'published'
    holiday.published_at ||= Time.current if holiday.status == 'published'
    holiday.created_by_user_id ||= User.current.id
    holiday.updated_by_user_id = User.current.id
    if holiday.save
      WkHrAuditLog.record!('holiday.saved', nil, { :holiday => holiday.id })
      flash[:notice] = l(:notice_successful_update)
      redirect_to action: 'holiday_detail', id: holiday.id
    else
      flash[:error] = holiday.errors.full_messages.join('<br>')
      @calendar = holiday.calendar
      load_holiday_lookups
      render :holiday_form
    end
  end

  def holiday_deactivate
    holiday = WkPublicHoliday.find_by(:id => params[:id])
    if holiday.nil?
      render_404
      return
    end
    holiday.update(:status => 'inactive')
    flash[:notice] = l(:notice_successful_update)
    redirect_to action: 'holiday_detail', id: holiday.id
  end

  def holiday_archive
    holiday = WkPublicHoliday.find_by(:id => params[:id])
    if holiday.nil?
      render_404
      return
    end
    holiday.update(:status => 'archived')
    flash[:notice] = l(:notice_successful_update)
    redirect_to action: 'holiday_detail', id: holiday.id
  end

  # Copies the holiday into another calendar.
  def holiday_duplicate
    holiday = WkPublicHoliday.find_by(:id => params[:id])
    if holiday.nil?
      render_404
      return
    end
    target = WkHolidayCalendar.find_by(:id => params[:calendar_id])
    if target.nil?
      flash[:error] = l(:notice_not_authorized)
      redirect_to action: 'holiday_detail', id: holiday.id
      return
    end
    copy = holiday.dup
    copy.calendar_id = target.id
    copy.created_by_user_id = User.current.id
    copy.updated_by_user_id = User.current.id
    copy.save
    flash[:notice] = l(:notice_successful_create)
    redirect_to action: 'holiday_detail', id: copy.id
  end

  # Adds the dates of one more year to the holiday.
  def occurrence_create
    holiday = WkPublicHoliday.find_by(:id => params[:id])
    if holiday.nil?
      render_404
      return
    end
    attrs = params[:occurrence] || {}
    occurrence = WkHolidayOccurrence.new(:holiday_id => holiday.id)
    occurrence.start_on = parse_date(attrs[:start_on])
    occurrence.end_on = parse_date(attrs[:end_on]) || occurrence.start_on
    occurrence.name = attrs[:name].presence
    occurrence.status = 'active'
    if occurrence.start_on.present? && occurrence.save
      flash[:notice] = l(:notice_successful_create)
    else
      flash[:error] = occurrence.errors.full_messages.join('<br>')
    end
    redirect_to action: 'holiday_detail', id: holiday.id
  end

  def occurrence_update
    occurrence = WkHolidayOccurrence.find_by(:id => params[:id])
    if occurrence.nil?
      render_404
      return
    end
    attrs = params[:occurrence] || {}
    occurrence.start_on = parse_date(attrs[:start_on]) || occurrence.start_on
    occurrence.end_on = parse_date(attrs[:end_on])
    occurrence.name = attrs[:name].presence
    if occurrence.save
      flash[:notice] = l(:notice_successful_update)
    else
      flash[:error] = occurrence.errors.full_messages.join('<br>')
    end
    redirect_to action: 'holiday_detail', id: occurrence.holiday_id
  end

  def occurrence_cancel
    occurrence = WkHolidayOccurrence.find_by(:id => params[:id])
    if occurrence.nil?
      render_404
      return
    end
    occurrence.update(:status => 'cancelled')
    flash[:notice] = l(:notice_successful_update)
    redirect_to action: 'holiday_detail', id: occurrence.holiday_id
  end

  # Adds or removes one holiday for one person.
  def employee_override_save
    user = User.find_by(:id => params[:user_id])
    if user.nil?
      render_404
      return
    end
    attrs = params[:override] || {}
    occurrence = WkHolidayOccurrence.find_by(:id => attrs[:occurrence_id])
    date = occurrence.present? ? occurrence.start_on : parse_date(attrs[:override_date])
    if date.nil? || attrs[:reason].blank?
      flash[:error] = l(:notice_not_authorized)
      redirect_to action: 'employee_settings', user_id: user.id
      return
    end
    state = attrs[:override_action].to_s == 'exclude' ? 'workday' : 'holiday'
    override = WkHolidayOverride.find_or_initialize_by(:user_id => user.id, :override_date => date)
    override.state = state
    override.note = attrs[:reason]
    override.created_by_user_id ||= User.current.id
    if override.save
      flash[:notice] = l(:notice_successful_update)
    else
      flash[:error] = override.errors.full_messages.join('<br>')
    end
    redirect_to action: 'employee_settings', user_id: user.id
  end

  def employee_work_calendar_save
    user = User.find_by(:id => params[:user_id])
    if user.nil?
      render_404
      return
    end
    attrs = params[:work_calendar] || {}
    calendar = WkLeaveCalendar.find_by(:id => attrs[:work_calendar_id])
    if calendar.nil?
      flash[:error] = l(:notice_not_authorized)
      redirect_to action: 'employee_settings', user_id: user.id
      return
    end
    entry = WkEmployeeWorkCalendar.find_or_initialize_by(:user_id => user.id, :leave_calendar_id => calendar.id,
                                                         :effective_from => parse_date(attrs[:effective_from]) || Date.current)
    entry.effective_to = parse_date(attrs[:effective_to])
    entry.created_by_user_id ||= User.current.id
    if entry.save
      flash[:notice] = l(:notice_successful_update)
    else
      flash[:error] = entry.errors.full_messages.join('<br>')
    end
    redirect_to action: 'employee_settings', user_id: user.id
  end

  # Import holidays: upload a CSV (checked row by row before anything is saved),
  # export the holidays of one calendar and year, and the import history.
  def import
    @calendars = WkHolidayCalendar.order(:year => :desc, :name => :asc).to_a
    @imports = WkHrAuditLog.where(:action => 'import.confirmed').recent.limit(20).to_a
  end

  def load_holiday_lookups
    @categories = WkHolidayCategory.order(:sort_order, :name).to_a
    @departments = WkCrmEnumeration.where(:enum_type => 'DP').order(:name).to_a
    @locations = WkLocation.order(:name).to_a
    @groups = WkHolidayGroup.order(:name).to_a
  end

  private

  def check_holiday_admin_perm
    render_403 unless validateERPPermission('A_EMP')
  end

  def load_lookups
    @users = User.active.order(:firstname, :lastname).to_a
    @holiday_calendars = WkHolidayCalendar.order(:year => :desc, :name => :asc).to_a
    @leave_calendars = WkLeaveCalendar.order(:name).to_a
    @departments = WkCrmEnumeration.where(:enum_type => 'DP').order(:name).to_a
    @locations = WkLocation.order(:name).to_a
  end

  def holiday_csv_cell(value)
    text = value.to_s
    text.include?(',') || text.include?('"') || text.include?("\n") ? '"' + text.gsub('"', '""') + '"' : text
  end

  def parse_date(value)
    return nil if value.blank?
    Date.parse(value.to_s)
  rescue ArgumentError
    nil
  end
end
