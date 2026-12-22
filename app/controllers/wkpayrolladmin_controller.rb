class WkpayrolladminController < WkbaseController
  menu_item :wkpayroll
  include WktimeHelper

  before_action :require_login
  before_action :check_payroll_admin_perm
  # An employee may fetch their own payslip; the record ownership check inside
  # the actions decides who is allowed.
  skip_before_action :check_payroll_admin_perm, :only => [:payslip_download, :payslip_pdf]
  # Payslips are mostly driven by machines: the list, one payslip, create /
  # update, delete, reissue, withdraw and the manual lines are also JSON / XML.
  accept_api_auth :payslips, :payslip_show, :payslip_save, :payslip_destroy,
                  :payslip_reissue, :payslip_withdraw, :payslip_line_save, :payslip_line_destroy

  # ---- Groups ----
  def groups
    @groups = WkPayrollGroup.order(:name).to_a
  end

  # One payroll group: its periods and exports.
  def group_show
    @group = WkPayrollGroup.find_by(:id => params[:id])
    if @group.nil?
      render_404
      return
    end
    @periods = WkPayrollPeriod.order(:starts_on => :desc).to_a
    @runs = WkPayrollRun.includes(:period).order(:id => :desc).limit(50).to_a
    @employee_count = WkPayrollAssignment.where(:payroll_group_id => @group.id).count
  end

  def group_edit
    @group = params[:id].present? ? WkPayrollGroup.find_by(:id => params[:id]) : WkPayrollGroup.new
    if @group.nil?
      render_404
      return
    end
    load_group_options
  end

  def group_save
    group = params[:id].present? ? WkPayrollGroup.find_by(:id => params[:id]) : WkPayrollGroup.new
    if group.nil?
      render_403
      return
    end
    attrs = params[:group] || {}
    group.name = attrs[:name]
    group.description = attrs[:description]
    group.active = attrs[:active].to_s == '1'
    group.code = attrs[:code].to_s.strip.presence
    group.frequency = attrs[:frequency].presence || 'monthly'
    group.first_period_on = attrs[:first_period_on].presence
    group.lock_reminder_days = attrs[:lock_reminder_days].presence
    group.mode = attrs[:mode].presence
    group.currency = attrs[:currency].presence
    group.country_code = attrs[:country_code].presence
    group.proration_basis = attrs[:proration_basis].presence
    group.unpaid_leave = attrs[:unpaid_leave].presence
    group.rule_pack_id = attrs[:rule_pack_id].presence
    group.variance_threshold = attrs[:variance_threshold].presence
    group.approval_levels = attrs[:approval_levels].presence
    group.export_format = attrs[:export_format].presence || 'csv'
    group.date_format = attrs[:date_format].presence
    group.decimal_mark = attrs[:decimal_mark].presence
    group.column_separator = attrs[:column_separator].presence
    group.notify_webhook = attrs[:notify_webhook].presence
    if group.save
      WkHrAuditLog.record!('payroll.group_saved', nil, { :group => group.name })
      flash[:notice] = l(:notice_successful_update)
      redirect_to action: 'group_show', id: group.id
    else
      flash.now[:error] = group.errors.full_messages.join('<br>')
      @group = group
      load_group_options
      render :group_edit
    end
  end

  # Add one export column mapping to a group.
  def group_mapping_save
    group = WkPayrollGroup.find_by(:id => params[:id])
    if group.nil?
      render_404
      return
    end
    attrs = params[:mapping] || {}
    mapping = WkPayrollCodeMapping.new
    mapping.payroll_group_id = group.id
    mapping.position = attrs[:position].presence || (group.code_mappings.count + 1)
    mapping.event_code = (attrs[:external_code].presence || attrs[:event_code]).to_s.strip.presence
    mapping.redmine_code = (attrs[:internal_code].presence || attrs[:redmine_code]).to_s.strip.presence
    mapping.column_heading = attrs[:column_heading].to_s.strip.presence
    mapping.leave_out = attrs[:excluded].to_s == '1' || attrs[:leave_out].to_s == '1'
    if mapping.save
      flash[:notice] = l(:notice_successful_update)
    else
      flash[:error] = mapping.errors.full_messages.join('<br>')
    end
    redirect_to action: 'group_edit', id: group.id
  end

  def group_mapping_destroy
    mapping = WkPayrollCodeMapping.find_by(:id => params[:id])
    group_id = mapping.payroll_group_id if mapping
    mapping.destroy if mapping
    flash[:notice] = l(:notice_successful_delete)
    redirect_to action: 'group_edit', id: group_id
  end

  def load_group_options
    @rule_packs = WkPayrollRulePack.order(:name).to_a
    @countries = WkPayslipCountry.order(:country).to_a
  end

  def group_destroy
    WkPayrollGroup.find_by(:id => params[:id])&.destroy
    flash[:notice] = l(:notice_successful_delete)
    redirect_to action: 'groups'
  end

  # ---- Identifiers ----
  def identifiers
    @identifiers = WkPayrollIdentifier.includes(:user).order(:user_id, :kind).to_a
    @users = User.active.order(:firstname, :lastname).to_a
  end

  def identifier_save
    entry = WkPayrollIdentifier.find_or_initialize_by(:user_id => params[:identifier][:user_id], :kind => params[:identifier][:kind])
    entry.value = params[:identifier][:value]
    entry.note = params[:identifier][:note]
    if entry.save
      flash[:notice] = l(:notice_successful_update)
    else
      flash[:error] = entry.errors.full_messages.join('<br>')
    end
    redirect_to action: 'employee_identifiers'
  end

  def identifier_destroy
    WkPayrollIdentifier.find_by(:id => params[:id])&.destroy
    flash[:notice] = l(:notice_successful_delete)
    redirect_to action: 'employee_identifiers'
  end

  # ---- Periods ----
  def periods
    @periods = WkPayrollPeriod.order(:starts_on => :desc).to_a
  end

  def period_save
    period = params[:id].present? ? WkPayrollPeriod.find_by(:id => params[:id]) : WkPayrollPeriod.new
    if period.nil?
      render_403
      return
    end
    attrs = param_hash(params[:period])
    if params[:period_date].present?
      # "Any day in the period": the period follows the group's schedule.
      group = WkPayrollGroup.find_by(:id => params[:group_id])
      day = parse_date(params[:period_date])
      if group.present? && day.present?
        bounds = group.period_bounds_for(day)
        attrs[:starts_on] = bounds[0]
        attrs[:ends_on] = bounds[1]
        attrs[:name] = day.strftime('%B %Y')
      end
    end
    period.name = attrs[:name]
    period.starts_on = attrs[:starts_on].presence
    period.ends_on = attrs[:ends_on].presence
    period.status = attrs[:status].presence || 'open'
    if period.save
      flash[:notice] = l(:notice_successful_update)
    else
      flash[:error] = period.errors.full_messages.join('<br>')
    end
    redirect_to action: 'periods'
  end

  # One payroll period: its runs, its inputs and its exports.
  def period_show
    @period = WkPayrollPeriod.find_by(:id => params[:id])
    if @period.nil?
      render_404
      return
    end
    @runs = WkPayrollRun.where(:period_id => @period.id).order(:id => :desc).to_a
    @q = params[:q].to_s.strip
    @code = params[:code].to_s.strip
    @source = params[:source].presence || params[:provider].to_s.strip
    payslips = WkPayslip.where(:period_name => @period.name).includes(:user).to_a
    @inputs = payslips.flat_map do |p|
      p.lines.to_a.map { |line| { :employee => p.user&.name.to_s, :code => line.code.to_s,
                                 :source => line.source.to_s, :quantity => 1,
                                 :dates => @period.starts_on.to_s + ' - ' + @period.ends_on.to_s,
                                 :details => line.name.to_s } }
    end
    if @q.present?
      needle = @q.downcase
      @inputs = @inputs.select { |i| i[:employee].to_s.downcase.include?(needle) || i[:code].to_s.downcase.include?(needle) }
    end
    @inputs = @inputs.select { |i| i[:code] == @code } if @code.present?
    @inputs = @inputs.select { |i| i[:source] == @source } if @source.present?
    @codes = @inputs.map { |i| i[:code] }.reject(&:blank?).uniq.sort
    @sources = @inputs.map { |i| i[:source] }.reject(&:blank?).uniq.sort
    @exports = WkPayrollExport.where(:period_id => @period.id).recent.limit(50).to_a
  end

  def period_lock
    period = WkPayrollPeriod.find_by(:id => params[:id])
    if period.present?
      period.update(:status => 'locked')
      WkHrAuditLog.record!('payroll.period_locked', nil, { :period => period.name })
      flash[:notice] = l(:notice_successful_update)
      redirect_to action: 'period_show', id: period.id
      return
    end
    render_404
  end

  # Reopens a locked period: the inputs can change again and the next lock
  # freezes a new revision. A reason is kept in the audit trail.
  def period_reopen
    period = WkPayrollPeriod.find_by(:id => params[:id])
    if period.nil?
      render_404
      return
    end
    reason = params[:reason].to_s.strip
    if reason.empty?
      flash[:error] = l(:error_wk_payroll_reason_required)
      redirect_to action: 'period_show', id: period.id
      return
    end
    period.update(:status => 'open')
    WkHrAuditLog.record!('payroll.period_reopened', nil, { :period => period.name, :reason => reason })
    flash[:notice] = l(:notice_wk_period_reopened)
    redirect_to action: 'period_show', id: period.id
  end

  # Calculates payroll for the period: a new run holding the period's payslips.
  def period_run
    period = WkPayrollPeriod.find_by(:id => params[:id])
    if period.nil?
      render_404
      return
    end
    if period.status == 'locked'
      flash[:error] = l(:error_wk_payroll_period_locked)
      redirect_to action: 'period_show', id: period.id
      return
    end
    run = WkPayrollRun.new(:period_id => period.id, :status => 'draft', :started_at => Time.current)
    if run.save
      count = WkPayrollCalculator.calculate_run(run)
      run.update(:status => 'processing', :completed_at => Time.current)
      WkHrAuditLog.record!('payroll.run_calculated', nil, { :period => period.name, :run => run.id, :payslips => count })
      flash[:notice] = l(:notice_wk_run_calculated, :count => count)
      redirect_to action: 'run_show', id: run.id
      return
    end
    flash[:error] = run.errors.full_messages.join('<br>')
    redirect_to action: 'period_show', id: period.id
  end

  # Creates an export of the period's results and sends the file back. The
  # export is kept in the period's export history.
  def period_export
    period = WkPayrollPeriod.find_by(:id => params[:id])
    if period.nil?
      render_404
      return
    end
    adapter = params[:adapter].to_s
    adapter = 'csv' unless WkPayrollExport::ADAPTERS.include?(adapter)
    run = WkPayrollRun.where(:period_id => period.id).order(:id => :desc).first
    payslips = run.present? ? WkPayslip.where(:payroll_run_id => run.id).includes(:user).order(:user_id).to_a :
                              WkPayslip.where(:period_name => period.name).includes(:user).order(:user_id).to_a
    export = WkPayrollExport.create(:period_id => period.id, :adapter => adapter,
                                    :revision => WkPayrollExport.where(:period_id => period.id).count + 1,
                                    :created_by_user_id => User.current.id)
    WkHrAuditLog.record!('payroll.period_exported', nil, { :period => period.name, :adapter => adapter })
    if adapter == 'json'
      send_data(payroll_export_json(payslips).to_json, :type => 'application/json',
                :filename => "payroll-#{period.id}.json")
    else
      send_data(payroll_export_csv(payslips), :type => 'text/csv',
                :filename => "payroll-#{period.id}.csv")
    end
  end

  # One payroll run: employees, approvals, payslips, revisions.
  def run_show
    @run = WkPayrollRun.includes(:period).find_by(:id => params[:id])
    if @run.nil?
      render_404
      return
    end
    @payslips = WkPayslip.where(:payroll_run_id => @run.id).includes(:user).to_a
    @payslips = WkPayslip.where(:period_name => @run.period&.name).includes(:user).to_a if @payslips.empty?
    previous = WkPayrollRun.where('id < ?', @run.id).order(:id => :desc).first
    @previous_net = {}
    if previous.present?
      WkPayslip.where(:payroll_run_id => previous.id).to_a.each { |p| @previous_net[p.user_id] = p.net.to_f }
    end
    @approvals = WkPayrollRun::STATUSES.map { |status| { :status => status, :count => WkPayrollRun.where(:status => status).count } }
    @employees = User.active.order(:firstname, :lastname).to_a
    @components = WkCompensationComponent.order(:code).to_a
  end

  # One employee's calculation inside a run.
  def run_employee
    @run = WkPayrollRun.includes(:period).find_by(:id => params[:id])
    @user = User.find_by(:id => params[:employee_id])
    if @run.nil? || @user.nil?
      render_404
      return
    end
    @payslip = WkPayslip.where(:user_id => @user.id, :period_name => @run.period&.name).first
    @lines = @payslip.present? ? @payslip.lines.to_a : []
    period = @run.period
    @basis = if period.present? && @payslip.present?
               { :days_in_period => (period.ends_on - period.starts_on).to_i + 1,
                 :payable_days => (period.starts_on..period.ends_on).count { |d| ![0, 6].include?(d.wday) },
                 :base_pay => @payslip.gross.to_f }
             else
               {}
             end
  end

  def period_destroy
    period = WkPayrollPeriod.find_by(:id => params[:id])
    if period.nil?
      flash[:error] = l(:notice_not_authorized)
    elsif period.runs.exists?
      flash[:error] = l(:error_wk_payroll_period_in_use)
    else
      period.destroy
      flash[:notice] = l(:notice_successful_delete)
    end
    redirect_to action: 'periods'
  end

  # ---- Runs ----
  def runs
    @runs = WkPayrollRun.includes(:period).order(:id => :desc).to_a
    @periods = WkPayrollPeriod.order(:starts_on => :desc).to_a
  end

  def run_create
    period = WkPayrollPeriod.find_by(:id => params[:run][:period_id])
    if period.nil?
      flash[:error] = l(:notice_not_authorized)
      redirect_to action: 'runs'
      return
    end
    run = WkPayrollRun.new(:period_id => period.id, :status => 'draft', :started_at => Time.current)
    if run.save
      flash[:notice] = l(:notice_successful_update)
      generate_run_payslips(run) if params[:run][:generate].to_s == '1'
    else
      flash[:error] = run.errors.full_messages.join('<br>')
    end
    redirect_to action: 'runs'
  end

  def run_update
    run = WkPayrollRun.find_by(:id => params[:id])
    if run.nil?
      render_403
      return
    end
    status = params[:status].to_s
    if WkPayrollRun::STATUSES.include?(status)
      run.update(:status => status, :completed_at => (status == 'completed' ? Time.current : run.completed_at))
      flash[:notice] = l(:notice_successful_update)
    end
    redirect_to action: 'runs'
  end

  # Marks a calculated run as verified: the figures were checked by a person.
  def run_verify
    run = WkPayrollRun.find_by(:id => params[:id])
    if run.nil?
      render_403
      return
    end
    if %w[cancelled].include?(run.status)
      flash[:error] = l(:error_wk_payroll_run_cancelled)
      redirect_to action: 'run_show', id: run.id
      return
    end
    run.update(:status => 'verified', :verified_at => Time.current, :verified_by_user_id => User.current.id)
    WkHrAuditLog.record!('payroll.run_verified', nil, { :run => run.id, :period => run.period&.name })
    flash[:notice] = l(:notice_wk_run_verified)
    redirect_to action: 'run_show', id: run.id
  end

  # Cancels a run: the reason is kept with it.
  def run_cancel
    run = WkPayrollRun.find_by(:id => params[:id])
    if run.nil?
      render_403
      return
    end
    reason = params[:reason].to_s.strip
    if reason.empty?
      flash[:error] = l(:error_wk_payroll_reason_required)
      redirect_to action: 'run_show', id: run.id
      return
    end
    run.update(:status => 'cancelled', :cancel_reason => reason)
    WkHrAuditLog.record!('payroll.run_cancelled', nil, { :run => run.id, :reason => reason })
    flash[:notice] = l(:notice_wk_run_cancelled)
    redirect_to action: 'run_show', id: run.id
  end

  # Adds a manual adjustment to one employee's payslip in the run: a payslip
  # line that survives a recalculation.
  def run_adjustments
    run = WkPayrollRun.find_by(:id => params[:id])
    if run.nil?
      render_403
      return
    end
    attrs = param_hash(params[:adjustment])
    employee = User.find_by(:id => attrs[:employee_id])
    component = WkCompensationComponent.find_by(:id => attrs[:component_id])
    if employee.nil? || component.nil? || attrs[:amount].to_f.zero?
      flash[:error] = l(:error_wk_adjustment_incomplete)
      redirect_to action: 'run_show', id: run.id
      return
    end
    payslip = WkPayslip.find_or_initialize_by(:user_id => employee.id, :period_name => run.period&.name)
    payslip.payroll_run_id = run.id
    payslip.status = 'draft' if payslip.new_record?
    if payslip.save
      line = WkPayslipLine.new(:payslip_id => payslip.id, :component_id => component.id, :code => component.code.to_s,
                               :name => component.name.to_s, :kind => component.kind.to_s, :basis => 'manual',
                               :amount => attrs[:amount].to_f.round(2), :source => 'adjustment', :sort_order => 990,
                               :note => attrs[:note].to_s.strip.presence)
      if line.save
        payslip.recalculate_totals!
        WkHrAuditLog.record!('payroll.adjustment_added', employee,
                             { :run => run.id, :component => component.code, :amount => line.amount.to_f, :note => line.note })
        flash[:notice] = l(:notice_wk_adjustment_added)
      else
        flash[:error] = line.errors.full_messages.join('<br>')
      end
    else
      flash[:error] = payslip.errors.full_messages.join('<br>')
    end
    redirect_to action: 'run_show', id: run.id
  end

  # Retroactive differences: earlier finalized periods are recalculated with
  # today's data and the difference of each employee is added to this run.
  def run_retro
    run = WkPayrollRun.find_by(:id => params[:id])
    if run.nil?
      render_403
      return
    end
    from = parse_date(params[:from])
    if from.nil? || run.period.nil?
      flash[:error] = l(:error_wk_payroll_reason_required)
      redirect_to action: 'run_show', id: run.id
      return
    end
    earlier = WkPayrollPeriod.where('ends_on < ?', run.period.starts_on).where('ends_on >= ?', from).order(:starts_on).to_a
    adjustments = 0
    run.payslips.includes(:user).each do |payslip|
      difference = 0.0
      earlier.each do |period|
        old_payslip = WkPayslip.find_by(:user_id => payslip.user_id, :period_name => period.name)
        next if old_payslip.nil? || !old_payslip.calculated?
        preview = WkPayrollCalculator.preview(old_payslip, period)
        difference += preview.net.to_f - old_payslip.net.to_f
      end
      difference = difference.round(2)
      next if difference.zero?
      next if payslip.lines.exists?(:source => 'retro')
      line = WkPayslipLine.new(:payslip_id => payslip.id, :code => 'RETRO', :name => l(:label_wk_retro_difference),
                               :kind => difference >= 0 ? 'earning' : 'deduction', :basis => 'manual',
                               :amount => difference.abs.round(2), :source => 'retro', :sort_order => 995,
                               :note => l(:label_wk_retro_note, :from => from.to_s))
      adjustments += 1 if line.save
      payslip.recalculate_totals! if line.persisted?
    end
    WkHrAuditLog.record!('payroll.retro_calculated', nil, { :run => run.id, :from => from.to_s, :adjustments => adjustments })
    flash[:notice] = l(:notice_wk_retro_calculated, :count => adjustments)
    redirect_to action: 'run_show', id: run.id
  end

  # Reproducibility check: recalculates every payslip of the run from the
  # stored inputs and reports the ones whose net no longer matches.
  def run_reproduce
    run = WkPayrollRun.find_by(:id => params[:id])
    if run.nil? || run.period.nil?
      render_403
      return
    end
    mismatches = []
    run.payslips.includes(:user).each do |payslip|
      preview = WkPayrollCalculator.preview(payslip, run.period)
      next if (preview.net.to_f - payslip.net.to_f).abs < 0.01
      mismatches << payslip.user&.name.to_s
    end
    if mismatches.empty?
      flash[:notice] = l(:notice_wk_run_reproducible)
    else
      flash[:error] = l(:error_wk_run_not_reproducible, :count => mismatches.size, :names => mismatches.join(', '))
    end
    redirect_to action: 'run_show', id: run.id
  end

  # ---- Payslips ----
  def payslips
    load_payslip_list
  end

  # Payroll admin landing page: the payslip list, as on the scrap's Payslips page.
  def index
    load_payslip_list
    render :payslips
  end

  # Shared by the index and the payslips action: the list with its four filters.
  def load_payslip_list
    @q = params[:q].to_s.strip
    @status = params[:status].presence
    @year = params[:year].presence
    @company = params[:company].presence
    @payslips = WkPayslip.includes(:user).recent.limit(200).to_a
    @users = User.active.order(:firstname, :lastname).to_a
    if @q.present?
      needle = @q.downcase
      @payslips = @payslips.select { |p| p.period_name.to_s.downcase.include?(needle) || p.user&.name.to_s.downcase.include?(needle) }
    end
    @payslips = @payslips.select { |p| p.status == @status } if @status.present?
    if @year.present?
      @payslips = @payslips.select { |p| (p.payment_date || p.issued_on).to_s.start_with?(@year.to_s) }
    end
    @payslips = @payslips.select { |p| p.company_name == @company } if @company.present?
    @statuses = WkPayslip::STATUSES
    @periods = WkPayrollPeriod.order(:starts_on => :desc).to_a
    @period_names = @periods.map(&:name)
    open_period = @periods.find { |p| p.status == 'open' }
    @default_period_name = (open_period || @periods.first)&.name
    @years = (WkPayslip.all.to_a.map { |p| (p.payment_date || p.issued_on)&.year }).compact.uniq.sort.reverse
    @companies = WkPayslip.all.to_a.map(&:company_name).reject(&:blank?).uniq.sort
  end

  def payslip_save
    payslip = params[:id].present? ? WkPayslip.find_by(:id => params[:id]) : WkPayslip.new
    if payslip.nil?
      render_403
      return
    end
    payslip.user_id = params[:payslip][:user_id]
    payslip.period_name = params[:payslip][:period_name]
    payslip.gross = params[:payslip][:gross].presence || 0
    payslip.deductions = params[:payslip][:deductions].presence || 0
    payslip.net = payslip.gross.to_f - payslip.deductions.to_f
    payslip.status = params[:payslip][:status].presence || 'draft'
    payslip.issued_on = params[:payslip][:issued_on].presence
    was_new = payslip.new_record?
    if payslip.save
      payslip.assign_reference! if payslip.reference.blank?
      payslip.update(:sha256 => payslip.content_digest) if payslip.sha256.blank?
      respond_to do |format|
        format.html do
          flash[:notice] = l(:notice_successful_update)
          redirect_to action: 'payslips'
        end
        format.api do
          @payslip = payslip
          @lines = payslip.lines.to_a
          render :action => 'payslip_show', :status => (was_new ? 201 : 200)
        end
      end
    else
      respond_to do |format|
        format.html do
          flash[:error] = payslip.errors.full_messages.join('<br>')
          redirect_to action: 'payslips'
        end
        format.api { render_api_errors(payslip.errors.full_messages) }
      end
    end
  end

  def payslip_destroy
    payslip = WkPayslip.find_by(:id => params[:id])
    if payslip.nil?
      respond_to do |format|
        format.html do
          flash[:notice] = l(:notice_successful_delete)
          redirect_to action: 'payslips'
        end
        format.api { head :not_found }
      end
      return
    end
    payslip.destroy
    respond_to do |format|
      format.html do
        flash[:notice] = l(:notice_successful_delete)
        redirect_to action: 'payslips'
      end
      format.api { head :no_content }
    end
  end

  def payslip_download
    payslip = WkPayslip.find_by(:id => params[:id])
    if payslip.nil?
      render_403
      return
    end
    unless payslip.user_id == User.current.id || validateERPPermission('A_EMP')
      render_403
      return
    end
    user = payslip.user
    template = WkPayslipTemplate.active.order(:id).first
    if template.present? && template.body.present?
      text = template.body.to_s
                      .gsub('%{employee}', user&.name.to_s)
                      .gsub('%{period}', payslip.period_name.to_s)
                      .gsub('%{gross}', payslip.gross.to_s)
                      .gsub('%{deductions}', payslip.deductions.to_s)
                      .gsub('%{net}', payslip.net.to_s)
      send_data(text, :type => 'text/plain', :filename => "payslip-#{payslip.id}.txt")
      return
    end
    lines = []
    lines << "Payslip - #{payslip.period_name}"
    lines << "Employee: #{user&.name}"
    lines << "Gross: #{payslip.gross}"
    lines << "Deductions: #{payslip.deductions}"
    lines << "Net: #{payslip.net}"
    lines << "Status: #{payslip.status}"
    lines << "Issued: #{payslip.issued_on}"
    send_data(lines.join("\n"), :type => 'text/plain', :filename => "payslip-#{payslip.id}.txt")
  end

  # ---- Payroll rule packs ----
  def rule_packs
    @packs = WkPayrollRulePack.includes(:payroll_group).ordered.to_a
    @groups = WkPayrollGroup.order(:name).to_a
    @countries = WkPayslipCountry.order(:country).to_a
  end

  def rule_pack_edit
    @pack = params[:id].present? ? WkPayrollRulePack.find_by(:id => params[:id]) : WkPayrollRulePack.new
    if @pack.nil?
      render_403
      return
    end
    load_rule_pack_options
  end

  def rule_pack_save
    pack = params[:id].present? ? WkPayrollRulePack.find_by(:id => params[:id]) : WkPayrollRulePack.new
    if pack.nil?
      render_403
      return
    end
    attrs = params[:pack] || {}
    pack.name = attrs[:name]
    pack.code = attrs[:code].to_s.strip.presence
    pack.payroll_group_id = attrs[:payroll_group_id].presence
    pack.country_code = attrs[:country_code].presence
    pack.currency = attrs[:currency].presence
    pack.effective_from = attrs[:effective_from].presence
    pack.effective_to = attrs[:effective_to].presence
    pack.priority = attrs[:priority].presence || 0
    pack.active = attrs[:active].to_s != '0'
    pack.description = attrs[:description]
    pack.created_by_user_id ||= User.current.id
    if pack.save
      save_rule_pack_lines(pack)
      flash[:notice] = l(:notice_successful_update)
      redirect_to action: 'rule_packs'
    else
      flash[:error] = pack.errors.full_messages.join('<br>')
      @pack = pack
      load_rule_pack_options
      render :rule_pack_edit
    end
  end

  def rule_pack_destroy
    WkPayrollRulePack.find_by(:id => params[:id])&.destroy
    flash[:notice] = l(:notice_successful_delete)
    redirect_to action: 'rule_packs'
  end

  # ---- Payslip calculation ----
  def payslip_show
    @payslip = WkPayslip.find_by(:id => params[:id])
    if @payslip.nil?
      render_403
      return
    end
    unless @payslip.user_id == User.current.id || validateERPPermission('A_EMP') || validateERPPermission('A_ATTEND')
      render_403
      return
    end
    @lines = @payslip.lines.to_a
    @period = WkPayrollPeriod.find_by(:name => @payslip.period_name)
  end

  # A reissued payslip: a new revision, with the reason kept in the audit trail.
  def payslip_reissue
    payslip = WkPayslip.find_by(:id => params[:id])
    unless validateERPPermission('A_EMP') || validateERPPermission('A_ATTEND')
      render_403
      return
    end
    if payslip.nil?
      render_404
      return
    end
    if params[:reason].to_s.strip.empty?
      respond_to do |format|
        format.html do
          flash[:error] = l(:label_wk_reason_required)
          redirect_to action: 'payslip_show', id: payslip.id
        end
        format.api { render_api_errors([l(:label_wk_reason_required)]) }
      end
      return
    end
    reissued = payslip.reissue!
    WkHrAuditLog.record!('payslip.reissued', payslip.user, { :payslip => reissued.id, :previous_payslip => payslip.id,
                        :revision => reissued.revision, :reason => params[:reason].to_s })
    respond_to do |format|
      format.html do
        flash[:notice] = l(:notice_successful_update)
        redirect_to action: 'payslip_show', id: reissued.id
      end
      format.api do
        @payslip = reissued
        @lines = reissued.lines.to_a
        render :action => 'payslip_show', :status => 201
      end
    end
  end

  def payslip_withdraw
    payslip = WkPayslip.find_by(:id => params[:id])
    unless validateERPPermission('A_EMP') || validateERPPermission('A_ATTEND')
      render_403
      return
    end
    if payslip.nil?
      render_404
      return
    end
    if params[:reason].to_s.strip.empty?
      respond_to do |format|
        format.html do
          flash[:error] = l(:label_wk_reason_required)
          redirect_to action: 'payslip_show', id: payslip.id
        end
        format.api { render_api_errors([l(:label_wk_reason_required)]) }
      end
      return
    end
    payslip.update(:status => 'withdrawn')
    WkHrAuditLog.record!('payslip.withdrawn', payslip.user, { :payslip => payslip.id,
                        :reason => params[:reason].to_s })
    respond_to do |format|
      format.html do
        flash[:notice] = l(:notice_successful_update)
        redirect_to action: 'payslip_show', id: payslip.id
      end
      format.api do
        @payslip = payslip
        @lines = payslip.lines.to_a
        render :action => 'payslip_show'
      end
    end
  end

  # Manual line on a payslip: kept when the payslip is recalculated.
  def payslip_line_save
    payslip = WkPayslip.find_by(:id => params[:id])
    if payslip.nil?
      render_403
      return
    end
    unless validateERPPermission('A_EMP') || validateERPPermission('A_ATTEND')
      render_403
      return
    end
    attrs = params[:line] || {}
    line = params[:line_id].present? ? WkPayslipLine.find_by(:id => params[:line_id]) : WkPayslipLine.new
    if line.nil?
      render_403
      return
    end
    line.payslip_id = payslip.id
    line.code = attrs[:code].presence || 'MANUAL'
    line.name = attrs[:name]
    line.kind = WkPayslipLine::KINDS.include?(attrs[:kind].to_s) ? attrs[:kind].to_s : 'earning'
    line.basis = 'manual'
    line.amount = attrs[:amount].presence || 0
    line.source = 'manual'
    line.sort_order = attrs[:sort_order].presence || 500
    line.note = attrs[:note]
    if line.name.blank?
      respond_to do |format|
        format.html do
          flash[:error] = l(:error_wk_payslip_line_name)
          redirect_to action: 'payslip_show', id: payslip.id
        end
        format.api { render_api_errors(l(:error_wk_payslip_line_name)) }
      end
      return
    end
    if line.save
      payslip.recalculate_totals!
      respond_to do |format|
        format.html do
          flash[:notice] = l(:notice_successful_update)
          redirect_to action: 'payslip_show', id: payslip.id
        end
        format.api do
          @payslip = payslip.reload
          @lines = @payslip.lines.to_a
          render :action => 'payslip_show'
        end
      end
    else
      respond_to do |format|
        format.html do
          flash[:error] = line.errors.full_messages.join('<br>')
          redirect_to action: 'payslip_show', id: payslip.id
        end
        format.api { render_api_errors(line.errors.full_messages) }
      end
    end
  end

  def payslip_line_destroy
    line = WkPayslipLine.find_by(:id => params[:id])
    if line.nil?
      render_403
      return
    end
    payslip_id = line.payslip_id
    line.destroy
    payslip = WkPayslip.find_by(:id => payslip_id)
    payslip.recalculate_totals! if payslip.present?
    respond_to do |format|
      format.html do
        flash[:notice] = l(:notice_successful_delete)
        redirect_to action: 'payslip_show', id: payslip_id
      end
      format.api do
        if payslip.present?
          @payslip = payslip
          @lines = payslip.lines.to_a
          render :action => 'payslip_show'
        else
          head :no_content
        end
      end
    end
  end

  def payslip_calculate
    payslip = WkPayslip.find_by(:id => params[:id])
    if payslip.nil?
      render_403
      return
    end
    period = WkPayrollPeriod.find_by(:name => payslip.period_name)
    if period.nil?
      flash[:error] = l(:error_wk_payroll_no_period)
      redirect_to action: 'payslips'
      return
    end
    result = WkPayrollCalculator.calculate_payslip(payslip, period)
    flash[:notice] = l(:notice_wk_payslip_calculated, :gross => result.gross, :net => result.net)
    redirect_to action: 'payslip_show', id: payslip.id
  end

  def run_calculate
    run = WkPayrollRun.find_by(:id => params[:id])
    if run.nil?
      render_403
      return
    end
    count = WkPayrollCalculator.calculate_run(run)
    flash[:notice] = l(:notice_wk_run_calculated, :count => count)
    redirect_to action: 'runs'
  end

  # Same payslip, rendered as a PDF using the template when one is active.
  def payslip_pdf
    payslip = WkPayslip.find_by(:id => params[:id])
    if payslip.nil?
      render_403
      return
    end
    unless payslip.user_id == User.current.id || validateERPPermission('A_EMP')
      render_403
      return
    end
    send_data(build_payslip_pdf(payslip), :type => 'application/pdf', :filename => "payslip-#{payslip.id}.pdf")
  end

  # ---- Payslip templates ----
  # One payslip template.
  def payslip_template_show
    @template = WkPayslipTemplate.find_by(:id => params[:id])
    render_404 if @template.nil?
  end

  def payslip_templates
    @templates = WkPayslipTemplate.order(:name).to_a
  end

  def payslip_template_new
    @templates = WkPayslipTemplate.order(:name).to_a
    @countries = WkPayslipCountry.order(:country).to_a
    @entities = WkPayslipEntity.order(:name).to_a
  end

  def payslip_template_save
    template = params[:id].present? ? WkPayslipTemplate.find_by(:id => params[:id]) : WkPayslipTemplate.new
    if template.nil?
      render_403
      return
    end
    template.name = params[:template][:name]
    template.description = params[:template][:description]
    template.body = params[:template][:body]
    template.active = params[:template][:active].to_s == '1'
    template.country_code = params[:template][:country_code].to_s.presence
    template.entity_id = params[:template][:entity_id].presence
    template.layout = params[:template][:layout].presence
    template.paper_size = params[:template][:paper_size].presence
    template.logo_position = params[:template][:logo_position].presence
    template.accent_colour = params[:template][:accent_colour].presence
    template.footer_notes = params[:template][:footer_notes].presence
    template.sections = Array(params[:template][:sections]).reject(&:blank?).join(',') if params[:template].key?(:sections)
    if params[:template].key?(:section_order)
      template.section_order = Array(params[:template][:section_order]).reject(&:blank?).join(',')
    end
    source = params[:template][:copy_from_version_id].presence || params[:template][:start_from].presence
    if source.present? && template.new_record?
      origin = WkPayslipTemplate.find_by(:id => source)
      template.body = origin.body if origin.present? && template.body.blank?
    end
    if template.save
      flash[:notice] = l(:notice_successful_update)
    else
      flash[:error] = template.errors.full_messages.join('<br>')
    end
    redirect_to action: 'payslip_templates'
  end

  # "Save as new version": copies the published template into a new draft row
  # so the issued payslips keep referring to the version they were issued on.
  def payslip_template_draft
    template = WkPayslipTemplate.find_by(:id => params[:id])
    if template.nil?
      render_404
      return
    end
    draft = template.dup
    draft.name = template.name
    draft.published_version = 0
    draft.active = false
    if draft.save
      WkHrAuditLog.record!('payslip_template.draft_created', nil,
                           { :template => template.name, :source => template.id, :draft => draft.id })
      flash[:notice] = l(:notice_wk_tpl_draft_created)
      redirect_to action: 'payslip_template_show', id: draft.id
      return
    end
    flash[:error] = draft.errors.full_messages.join('<br>')
    redirect_to action: 'payslip_template_show', id: template.id
  end

  def payslip_template_destroy
    WkPayslipTemplate.find_by(:id => params[:id])&.destroy
    flash[:notice] = l(:notice_successful_delete)
    redirect_to action: 'payslip_templates'
  end

  # ---- Country rules ----
  def payslip_countries
    @countries = WkPayslipCountry.order(:country).to_a
  end

  # One country's payslip layout settings.
  def country_edit
    @country = params[:id].present? ? WkPayslipCountry.find_by(:id => params[:id]) : WkPayslipCountry.new
    if @country.nil?
      render_404
      return
    end
  end

  def payslip_country_save
    country = params[:id].present? ? WkPayslipCountry.find_by(:id => params[:id]) : WkPayslipCountry.new
    if country.nil?
      render_403
      return
    end
    attrs = params[:country] || {}
    country.country = attrs[:country]
    country.code = attrs[:code]
    country.notes = attrs[:notes]
    country.tax_rate = attrs[:tax_rate].presence
    country.tax_allowance = attrs[:tax_allowance].presence
    country.active = attrs[:active].to_s == '1'
    country.region_code = attrs[:region_code].to_s.strip.presence
    country.default_language = attrs[:default_language].presence
    country.payroll_frequency = attrs[:payroll_frequency].presence
    country.rtl_layout = attrs[:rtl_layout].to_s == '1'
    country.currency = attrs[:currency].to_s.strip.presence
    country.currency_symbol = attrs[:currency_symbol].to_s.presence
    country.symbol_position = attrs[:symbol_position].presence
    country.space_between_symbol = attrs[:space_between_symbol].to_s != '0'
    country.decimal_mark = attrs[:decimal_mark].presence
    country.thousands_separator = attrs[:thousands_separator].presence
    country.digit_grouping = attrs[:digit_grouping].presence
    country.decimal_places = attrs[:decimal_places].presence
    country.date_format = attrs[:date_format].presence
    country.visible_fields = Array(attrs[:visible_fields]).reject(&:blank?).join(',')
    country.required_employee_fields = Array(attrs[:required_employee_fields]).reject(&:blank?).join(',')
    country.required_employer_fields = Array(attrs[:required_employer_fields]).reject(&:blank?).join(',')
    country.statutory_fields = attrs[:statutory_fields]
    if country.save
      save_tax_brackets(country)
      flash[:notice] = l(:notice_successful_update)
      redirect_to action: 'payslip_countries'
    else
      flash.now[:error] = country.errors.full_messages.join('<br>')
      @country = country
      render :country_edit
    end
  end

  def payslip_country_destroy
    WkPayslipCountry.find_by(:id => params[:id])&.destroy
    flash[:notice] = l(:notice_successful_delete)
    redirect_to action: 'payslip_countries'
  end

  # CSV import of payroll IDs.
  def identifier_import
    @imported = params[:imported].to_i
  end

  def identifier_import_save
    file = params[:csv_file]
    count = 0
    if file.respond_to?(:read)
      file.read.each_line do |line|
        text = line.to_s.strip
        next if text.empty?
        parts = text.split(',')
        next if parts.size < 2
        user = User.active.detect { |u| u.login.to_s.downcase == parts[0].to_s.strip.downcase }
        next if user.nil?
        entry = WkPayrollIdentifier.find_or_initialize_by(:user_id => user.id, :kind => 'external')
        entry.value = parts[1].to_s.strip
        count += 1 if entry.save
      end
    end
    flash[:notice] = l(:notice_wk_payroll_ids_imported, :count => count)
    redirect_to action: 'employee_identifiers'
  end

  def employee_identifiers
    @only_missing = params[:missing].to_s == '1'
    @q = params[:q].to_s.strip
    @users = User.active.order(:firstname, :lastname).to_a
    @assignments = WkPayrollAssignment.includes(:payroll_group).to_a
    @groups = WkPayrollGroup.active.order(:name).to_a
    current = {}
    @assignments.each do |a|
      current[a.user_id] = a if a.current? && current[a.user_id].nil?
    end
    @current_map = current
    if @q.present?
      needle = @q.downcase
      @users = @users.select { |u| u.name.to_s.downcase.include?(needle) }
    end
  end

  def employee_identifiers_detail
    @user = User.find_by(:id => params[:user_id])
    if @user.nil?
      render_403
      return
    end
    @assignments = WkPayrollAssignment.where(:user_id => @user.id).order(:effective_from => :desc).to_a
    @groups = WkPayrollGroup.active.order(:name).to_a
  end

  def assignment_save
    user = User.find_by(:id => params[:user_id])
    if user.nil?
      render_403
      return
    end
    start_date = params[:assignment][:effective_from].presence
    if start_date.blank?
      flash[:error] = l(:error_wk_assignment_date_required)
      redirect_to action: 'employee_identifiers_detail', user_id: user.id
      return
    end

    if params[:assignment][:replace].to_s == '1'
      WkPayrollAssignment.where(:user_id => user.id).where('effective_to IS NULL OR effective_to >= ?', start_date.to_date)
                         .update_all(:effective_to => start_date.to_date - 1)
    end

    assignment = WkPayrollAssignment.new
    assignment.user_id = user.id
    assignment.payroll_group_id = params[:assignment][:payroll_group_id].presence
    assignment.payroll_ref = params[:assignment][:payroll_ref]
    assignment.effective_from = start_date.to_date
    assignment.effective_to = params[:assignment][:effective_to].presence
    if assignment.save
      flash[:notice] = l(:notice_successful_update)
    else
      flash[:error] = assignment.errors.full_messages.join('<br>')
    end
    redirect_to action: 'employee_identifiers_detail', user_id: user.id
  end

  def entities
    @entities = WkPayslipEntity.order(:name).to_a
  end

  def entity_new
    @entity = WkPayslipEntity.new(:reference_pattern => WkPayslipEntity::DEFAULT_REFERENCE_PATTERN,
                                  :fiscal_year_start_month => 1, :status => 'active')
  end

  def entity_edit
    @entity = WkPayslipEntity.find_by(:id => params[:id])
    render_403 if @entity.nil?
  end

  def entity_save
    entity = params[:id].present? ? WkPayslipEntity.find_by(:id => params[:id]) : WkPayslipEntity.new
    return render_403 if entity.nil?
    entity.name = params.dig(:entity, :name).to_s.strip
    entity.legal_name = params.dig(:entity, :legal_name).to_s.strip.presence
    entity.code = params.dig(:entity, :code).to_s.strip
    entity.country_code = params.dig(:entity, :country_code).to_s.strip.upcase.presence
    entity.region_code = params.dig(:entity, :region_code).to_s.strip.presence
    entity.default_currency = params.dig(:entity, :default_currency).to_s.strip.upcase.presence
    entity.address = params.dig(:entity, :address).to_s.strip.presence
    entity.registration = params.dig(:entity, :registration).to_s.strip.presence
    entity.contact_email = params.dig(:entity, :contact_email).to_s.strip.presence
    entity.contact_phone = params.dig(:entity, :contact_phone).to_s.strip.presence
    entity.reference_pattern = params.dig(:entity, :reference_pattern).to_s.strip
    month = params.dig(:entity, :fiscal_year_start_month).to_i
    entity.fiscal_year_start_month = (1..12).include?(month) ? month : 1
    status = params.dig(:entity, :status).to_s
    entity.status = WkPayslipEntity::STATUSES.include?(status) ? status : 'active'
    entity.created_by_user_id ||= User.current.id
    logo_error = apply_entity_logo(entity)
    if logo_error.nil? && entity.save
      WkHrAuditLog.record!('payslip.entity_saved', nil, { :entity => entity.name })
      flash[:notice] = l(:notice_successful_update)
      redirect_to action: 'entities'
    else
      @entity = entity
      flash.now[:error] = logo_error || entity.errors.full_messages.join('<br>')
      render(action: params[:id].present? ? :entity_edit : :entity_new)
    end
  end

  def entity_destroy
    entity = WkPayslipEntity.find_by(:id => params[:id])
    entity&.destroy
    WkHrAuditLog.record!('payslip.entity_deleted', nil, { :entity => entity&.name })
    flash[:notice] = l(:notice_successful_delete)
    redirect_to action: 'entities'
  end

  private
  # The logo is a PNG or JPEG of at most 512 KB. Returns an error message when
  # the upload is rejected, nil otherwise.
  def apply_entity_logo(entity)
    upload = params[:logo]
    return nil if upload.blank?
    content_type = upload.respond_to?(:content_type) ? upload.content_type.to_s : ''
    data = upload.respond_to?(:read) ? upload.read : nil
    return nil if data.blank?
    return 'Logo must be a PNG or JPEG image' unless %w[image/png image/jpeg].include?(content_type)
    return 'Logo must be at most 512 KB' if data.bytesize > WkPayslipEntity::LOGO_LIMIT
    entity.logo_data = data
    entity.logo_filename = upload.original_filename.to_s
    entity.logo_content_type = content_type
    nil
  end


  def parse_date(value)
    return nil if value.blank?
    Date.parse(value.to_s)
  rescue ArgumentError
    nil
  end

  def payroll_export_csv(payslips)
    columns = %w[employee_id employee_name period gross deductions net currency status]
    rows = payslips.map do |p|
      [p.user_id, p.user&.name, p.period_name, p.gross, p.deductions, p.net, p.currency, p.status]
    end
    ([columns.join(',')] + rows.map { |row| row.map { |v| csv_cell(v) }.join(',') }).join("\n") + "\n"
  end

  def payroll_export_json(payslips)
    payslips.map do |p|
      { :employee_id => p.user_id, :employee_name => p.user&.name, :period => p.period_name,
        :gross => p.gross.to_f, :deductions => p.deductions.to_f, :net => p.net.to_f,
        :currency => p.currency, :status => p.status }
    end
  end

  def csv_cell(value)
    text = value.to_s
    needs_quotes = text.include?(',') || text.include?('"') || text.include?("\n")
    needs_quotes ? '"' + text.gsub('"', '""') + '"' : text
  end

  def check_payroll_admin_perm
    render_403 unless validateERPPermission('A_EMP') || validateERPPermission('A_ATTEND')
  end

  def build_payslip_pdf(payslip)
    user = payslip.user
    template = WkPayslipTemplate.active.order(:id).first
    pdf = Redmine::Export::PDF::ITCPDF.new(current_language, 'P')
    pdf.add_page
    pdf.SetFontStyle('B', 14)
    pdf.RDMCell(0, 10, l(:label_wk_payslip), 0, 1, 'L')
    pdf.SetFontStyle('', 10)
    if template.present? && template.body.present?
      body = template.body.to_s
                    .gsub('%{employee}', user&.name.to_s)
                    .gsub('%{period}', payslip.period_name.to_s)
                    .gsub('%{gross}', payslip.gross.to_s)
                    .gsub('%{deductions}', payslip.deductions.to_s)
                    .gsub('%{net}', payslip.net.to_s)
      body.split("\n").each { |line| pdf.RDMCell(0, 6, line.to_s, 0, 1, 'L') }
    else
      rows = [[l(:label_employee), user&.name], [l(:label_wk_payroll_periods), payslip.period_name],
              [l(:label_wk_gross), payslip.gross], [l(:label_wk_deductions), payslip.deductions],
              [l(:label_wk_net), payslip.net], [l(:field_status), payslip.status],
              [l(:label_wk_issued_on), payslip.issued_on]]
      rows.each do |label, value|
        pdf.RDMCell(50, 8, label.to_s, 1, 0, 'L')
        pdf.RDMCell(0, 8, value.to_s, 1, 1, 'L')
      end
    end
    pdf.Output
  end

  # Payslips are produced by the payroll engine: employees come from their
  # payroll assignment and amounts from the rule pack / compensation structure.
  def generate_run_payslips(run)
    WkPayrollCalculator.calculate_run(run)
  end

  # Replaces the tax brackets of a country with the submitted rows.
  def save_tax_brackets(country)
    rows = params[:brackets]
    return if rows.blank?
    keep = []
    rows.each_value do |row|
      next if row[:from_amount].blank? && row[:rate].blank?
      bracket = WkPayslipTaxBracket.find_or_initialize_by(:id => row[:id].presence,
                                                          :payslip_country_id => country.id)
      bracket.from_amount = row[:from_amount].presence || 0
      bracket.to_amount = row[:to_amount].presence
      bracket.rate = row[:rate].presence || 0
      bracket.save
      keep << bracket.id
    end
    country.tax_brackets.where.not(:id => keep).destroy_all if keep.any?
  end

  def load_rule_pack_options
    @components = WkCompensationComponent.ordered.to_a
    @groups = WkPayrollGroup.order(:name).to_a
    @countries = WkPayslipCountry.order(:country).to_a
    @lines = @pack.persisted? ? @pack.lines.to_a : []
  end

  def save_rule_pack_lines(pack)
    rows = params[:lines]
    return if rows.blank?
    keep = []
    rows.each_value do |row|
      component_id = row[:component_id].presence
      next if component_id.blank?
      line = pack.lines.find_or_initialize_by(:component_id => component_id)
      line.use = row[:use].presence || 'yes'
      line.override_percent = row[:override_percent].presence
      line.sort_order = row[:sort_order].presence || 0
      line.save
      keep << line.id
    end
    pack.lines.where.not(:id => keep).destroy_all if keep.any?
  end
end
