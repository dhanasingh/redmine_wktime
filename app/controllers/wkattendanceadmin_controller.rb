class WkattendanceadminController < WkbaseController
  menu_item :wkattendance
  include WktimeHelper

  before_action :require_login
  before_action :check_attendance_admin_perm

  def index
    @policy_count = WkAttendancePolicy.count
    @correction_count = WkAttendanceCorrection.pending.count
    @today_count = WkAttendance.where('start_time >= ?', Date.current.beginning_of_day).count
    @policies = WkAttendancePolicy.order(:name).to_a
    @locations = WkLocation.order(:name).to_a
    @departments = WkCrmEnumeration.where(:enum_type => 'DP').order(:name).to_a
    @assignments = WkAttendancePolicyAssignment.active.includes(:policy).order(:id).to_a
  end

  # Assigns a policy to the organization, a department or a location.
  def policy_assign
    policy = WkAttendancePolicy.find_by(:id => params[:policy_id])
    if policy.nil?
      render_403
      return
    end
    kind = params[:assignment].to_h['target_kind'].to_s
    kind = 'organization' unless WkAttendancePolicyAssignment::TARGET_KINDS.include?(kind)
    target = kind == 'department' ? params[:assignment].to_h['department_id'].presence :
             (kind == 'location' ? params[:assignment].to_h['location_id'].presence : nil)
    assignment = WkAttendancePolicyAssignment.new(:policy_id => policy.id, :target_kind => kind,
                                                  :target_id => target,
                                                  :effective_from => params[:assignment].to_h['effective_from'].presence,
                                                  :active => true)
    if assignment.save
      flash[:notice] = l(:notice_successful_update)
    else
      flash[:error] = assignment.errors.full_messages.join('<br>')
    end
    redirect_to action: 'index'
  end

  def policy_end
    assignment = WkAttendancePolicyAssignment.find_by(:id => params[:id])
    if assignment.present?
      assignment.update(:active => false, :effective_to => Date.current)
      flash[:notice] = l(:notice_successful_update)
    end
    redirect_to action: 'index'
  end

  def policies
    @policies = WkAttendancePolicy.order(:name).to_a
    @policy = WkAttendancePolicy.new
    if params[:id].present?
      @policy = WkAttendancePolicy.find_by(:id => params[:id])
      if @policy.nil?
        render_404
        return
      end
    end
    @locations = WkLocation.order(:name).to_a
  end

  def policy_save
    policy = params[:id].present? ? WkAttendancePolicy.find_by(:id => params[:id]) : WkAttendancePolicy.new
    if policy.nil?
      render_403
      return
    end
    attr = params[:policy] || {}
    policy.name = attr[:name]
    policy.code = attr[:code].presence
    policy.grace_minutes = attr[:grace_minutes].presence || 0
    policy.auto_close_hours = attr[:auto_close_hours].presence
    policy.location_ids = Array(attr[:location_ids]).reject(&:blank?).join(',') if attr.key?(:location_ids)
    period_kind = attr[:period_kind].presence || attr[:timesheet_period].presence
    policy.timesheet_period = period_kind if period_kind.present?
    policy.round_to_minutes = attr[:round_to_minutes].presence || 0 if attr.key?(:round_to_minutes)
    policy.overtime_after_hours = attr[:overtime_after_hours].presence
    policy.break_after_hours = attr[:break_after_hours].presence
    policy.break_minutes = attr[:break_minutes].presence || 0 if attr.key?(:break_minutes)
    policy.redmine_time_entries = attr[:time_entries_mode].to_s == 'show' if attr.key?(:time_entries_mode)
    policy.web_clock = attr[:web_clock].to_s == '1' if attr.key?(:web_clock)
    policy.period_approval = attr[:period_approval].to_s == '1' if attr.key?(:period_approval)
    policy.description = attr[:description]
    policy.status = attr[:status].presence || 'active'
    if policy.save
      flash[:notice] = l(:notice_successful_update)
    else
      flash[:error] = policy.errors.full_messages.join('<br>')
    end
    redirect_to action: 'policies'
  end

  def policy_destroy
    WkAttendancePolicy.find_by(:id => params[:id])&.destroy
    flash[:notice] = l(:notice_successful_delete)
    redirect_to action: 'policies'
  end

  def corrections
    @state = params[:state].presence || 'pending'
    scope = WkAttendanceCorrection.includes(:user).recent
    scope = scope.where(:state => @state) unless @state == 'all'
    @corrections = scope.limit(200).to_a
    @pending_count = WkAttendanceCorrection.pending.count
  end

  def correction_decide
    correction = WkAttendanceCorrection.find_by(:id => params[:id])
    if correction.nil?
      render_403
      return
    end
    decision = params[:decision].to_s
    unless %w[approved rejected].include?(decision)
      flash[:error] = l(:notice_not_authorized)
      redirect_to action: 'corrections'
      return
    end
    correction.update(:state => decision, :decided_by_user_id => User.current.id, :decided_at => Time.current)
    flash[:notice] = l(:notice_successful_update)
    redirect_to action: 'corrections'
  end

  def team
    @from = params[:from].presence || Date.current.beginning_of_month.to_s
    @to = params[:to].presence || Date.current.end_of_month.to_s
    @q = params[:q].presence
    @department_id = params[:department_id].presence
    # An attendance admin sees everybody; a manager sees their direct reports.
    team_ids = validateERPPermission('A_ATTEND') ? User.active.pluck(:id) :
                                                  User.where(:parent_id => User.current.id).pluck(:id)
    @entries = WkAttendance.where(:user_id => team_ids)
                           .where('start_time >= ? AND start_time <= ?', @from.to_date.beginning_of_day, @to.to_date.end_of_day)
                           .includes(:user).order(:start_time => :desc).limit(200).to_a
    @team_users = User.where(:id => team_ids).order(:firstname, :lastname).to_a
    @departments = WkCrmEnumeration.where(:enum_type => 'DP').order(:name).to_a
    @open_entries = WkAttendance.where(:user_id => team_ids, :end_time => nil).where.not(:start_time => nil)
                                .includes(:user).order(:start_time).to_a
    today = WkAttendance.where(:user_id => team_ids).where('start_time >= ?', Date.current.beginning_of_day).to_a
    @today_by_user = today.group_by(&:user_id)
    @roster = roster_users(team_ids)
    @roster_total = @roster.size
  end

  # Team members shown on the Today table, narrowed by the search text and the
  # department filter.
  def roster_users(team_ids)
    users = User.where(:id => team_ids).order(:firstname, :lastname).to_a
    if @department_id.present?
      ids = WkUser.where(:user_id => team_ids, :department_id => @department_id.to_i).pluck(:user_id)
      users = users.select { |u| ids.include?(u.id) }
    end
    if @q.present?
      needle = @q.to_s.strip.downcase
      users = users.select { |u| u.name.to_s.downcase.include?(needle) || u.login.to_s.downcase.include?(needle) }
    end
    users
  end

  private

  def check_attendance_admin_perm
    render_403 unless validateERPPermission('A_ATTEND') || validateERPPermission('A_EMP')
  end
end
