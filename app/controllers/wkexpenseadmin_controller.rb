class WkexpenseadminController < WkbaseController
  menu_item :wkexpense
  include WktimeHelper

  before_action :require_login
  before_action :check_expense_admin_perm

  # Expense setup: categories, policies, exchange rates to EUR and the chain.
  def index
    @category_count = WkExpenseCategory.count
    @policy_count = WkExpensePolicy.count
    @claim_count = WkExpenseReport.count
    @advance_count = WkExpenseAdvance.count
    @categories = WkExpenseCategory.order(:sort_order, :name).to_a
    @policies = WkExpensePolicy.order(:priority => :asc, :id => :asc).to_a
    @rates = WkExpenseRate.order(:currency, :effective_on => :desc).to_a
    @approval_chain = WkExpensePolicy.approval_chain
  end

  def rate_save
    rate = WkExpenseRate.new
    attrs = params[:rate] || {}
    rate.currency = attrs[:currency].to_s.strip.upcase
    rate.rate = attrs[:rate]
    rate.effective_on = attrs[:effective_on].presence || Date.current
    rate.source = attrs[:source].presence || 'manual'
    if rate.currency.empty? || rate.rate.to_f <= 0
      flash[:error] = l(:error_wk_expense_rate_invalid)
    elsif rate.save
      flash[:notice] = l(:notice_successful_update)
    else
      flash[:error] = rate.errors.full_messages.join('<br>')
    end
    redirect_to action: 'index'
  end

  def rate_destroy
    WkExpenseRate.find_by(:id => params[:id])&.destroy
    flash[:notice] = l(:notice_successful_delete)
    redirect_to action: 'index'
  end

  def categories
    @categories = WkExpenseCategory.order(:sort_order, :name).to_a
  end

  def category_new
    @category = WkExpenseCategory.new(:kind => 'expense', :status => 'active', :sort_order => 0)
    render :category_form
  end

  def category_edit
    @category = WkExpenseCategory.find_by(:id => params[:id])
    if @category.nil?
      render_404
      return
    end
    render :category_form
  end

  def claim_new
    @report = WkExpenseReport.new
    @users = User.active.order(:firstname, :lastname).to_a
    @advances = WkExpenseAdvance.order(:id => :desc).to_a
  end

  def claim_show
    @report = WkExpenseReport.find_by(:id => params[:id])
    if @report.nil?
      render_404
      return
    end
    @lines = WkExpenseClaimLine.includes(:category).where(:report_id => @report.id).ordered.to_a
    @policy = WkExpensePolicy.resolve_for(@report.user)
    @findings = @lines.count { |line| line.policy_finding(@policy).present? }
    @payments = @report.payments.to_a
    @payment_methods = WkExpensePayment::METHODS
    @payment_key = SecureRandom.hex(16)
  end

  def advance_new
    @advance = WkExpenseAdvance.new
    @users = User.active.order(:firstname, :lastname).to_a
  end

  def policy_new
    @policy = WkExpensePolicy.new(:scope_kind => 'global', :status => 'active', :priority => 0,
                                  :effective_from => Date.current)
    @policy.rules.build
    load_policy_options
    render :policy_form
  end

  def policy_edit
    @policy = WkExpensePolicy.find_by(:id => params[:id])
    if @policy.nil?
      render_404
      return
    end
    @policy.rules.build if @policy.rules.empty?
    load_policy_options
    render :policy_form
  end

  def category_save
    category = params[:id].present? ? WkExpenseCategory.find_by(:id => params[:id]) : WkExpenseCategory.new
    if category.nil?
      render_403
      return
    end
    category.code = params[:category][:code]
    category.name = params[:category][:name]
    category.kind = params[:category][:kind].presence || 'expense'
    category.gl_code = params[:category][:gl_code]
    category.sort_order = params[:category][:sort_order].presence || 0
    category.receipt_above = params[:category][:receipt_above].presence
    category.status = params[:category][:status].presence || 'active'
    category.description = params[:category][:description]
    if category.save
      flash[:notice] = l(:notice_successful_update)
    else
      flash[:error] = category.errors.full_messages.join('<br>')
    end
    redirect_to action: 'categories'
  end

  def category_destroy
    WkExpenseCategory.find_by(:id => params[:id])&.destroy
    flash[:notice] = l(:notice_successful_delete)
    redirect_to action: 'categories'
  end

  def policies
    @policies = WkExpensePolicy.order(:priority => :asc, :id => :asc).to_a
    @scope_options = WkExpensePolicy.scope_options
  end

  def policy_save
    policy = params[:id].present? ? WkExpensePolicy.find_by(:id => params[:id]) : WkExpensePolicy.new
    if policy.nil?
      render_403
      return
    end
    policy.name = params[:policy][:name]
    policy.scope_kind = params[:policy][:scope_kind].presence || 'global'
    policy.scope_id = params[:policy][:scope_id].presence
    policy.priority = params[:policy][:priority].presence || 0
    policy.effective_from = params[:policy][:effective_from].presence
    policy.effective_to = params[:policy][:effective_to].presence
    policy.block_duplicates = params[:policy][:block_duplicates].to_s == '1'
    policy.allowed_currencies = params[:policy][:allowed_currencies]
    policy.mileage_rate = params[:policy][:mileage_rate].presence
    policy.mileage_unit = params[:policy][:mileage_unit].presence || 'km'
    policy.include_subdepartments = params[:policy][:include_subdepartments].to_s == '1'
    if params[:policy][:scope_kind].to_s == 'employee' && params[:policy][:scope_employee].present?
      policy.scope_id = params[:policy][:scope_employee]
    end
    policy.scope_kind = 'global' if policy.scope_kind == 'organization'
    policy.status = params[:policy][:status].presence || 'active'
    policy.description = params[:policy][:description]
    saved = policy.save
    if saved
      save_policy_rules(policy)
      flash[:notice] = l(:notice_successful_update)
    else
      flash[:error] = policy.errors.full_messages.join('<br>')
    end
    redirect_to action: 'index'
  end

  def policy_destroy
    WkExpensePolicy.find_by(:id => params[:id])&.destroy
    flash[:notice] = l(:notice_successful_delete)
    redirect_to action: 'policies'
  end

  def claims
    @scope = params[:scope].presence || 'mine'
    @status = params[:status].presence
    @q = params[:q].to_s.strip
    scope = WkExpenseReport.includes(:user).recent
    case @scope
    when 'mine' then scope = scope.where(:user_id => User.current.id)
    when 'team' then scope = scope.where(:user_id => User.active.where(:parent_id => User.current.id).pluck(:id))
    end
    scope = scope.where(:status => @status) if @status.present?
    claims = scope.limit(200).to_a
    if @q.present?
      needle = @q.downcase
      claims = claims.select do |c|
        c.reference.to_s.downcase.include?(needle) || c.title.to_s.downcase.include?(needle)
      end
    end
    @claims = claims
    @users = User.active.order(:firstname, :lastname).to_a
    @advances = WkExpenseAdvance.order(:id => :desc).to_a
  end

  def claim_save
    report = params[:id].present? ? WkExpenseReport.find_by(:id => params[:id]) : WkExpenseReport.new
    if report.nil?
      render_403
      return
    end
    report.user_id = params[:report][:user_id].presence || User.current.id
    report.title = params[:report][:title]
    report.purpose = params[:report][:purpose]
    report.reference = params[:report][:reference]
    report.total = params[:report][:total].presence || 0
    report.outstanding = params[:report][:outstanding].presence || report.total
    report.status = params[:report][:status].presence || 'draft'
    report.advance_id = params[:report][:advance_id].presence
    report.submitted_at = Time.current if %w[submitted approved paid partially_paid].include?(report.status.to_s) && report.submitted_at.blank?
    report.revision = report.revision.to_i.zero? ? 1 : report.revision
    policy = WkExpensePolicy.resolve_for(User.find_by(:id => report.user_id))
    if report.new_record? && policy.present? && policy.duplicate_claim?(User.find_by(:id => report.user_id), report.title)
      flash[:error] = l(:error_wk_expense_duplicate_claim, :policy => policy.name)
      redirect_to action: 'claims'
      return
    end
    if report.save
      settle_advance(report)
      flash[:notice] = l(:notice_successful_update)
    else
      flash[:error] = report.errors.full_messages.join('<br>')
    end
    redirect_to action: 'claims'
  end

  def claim_lines
    @report = WkExpenseReport.find_by(:id => params[:id])
    if @report.nil?
      render_403
      return
    end
    @lines = WkExpenseClaimLine.includes(:category).where(:report_id => @report.id).ordered.to_a
    @categories = WkExpenseCategory.where(:status => 'active').order(:sort_order, :name).to_a
    @advances = WkExpenseAdvance.where(:user_id => @report.user_id).order(:id => :desc).to_a
  end

  def claim_line_save
    report = WkExpenseReport.find_by(:id => params[:report_id])
    if report.nil?
      render_403
      return
    end
    attrs = params[:line] || {}
    line = params[:id].present? ? WkExpenseClaimLine.find_by(:id => params[:id]) : WkExpenseClaimLine.new
    if line.nil?
      render_403
      return
    end
    line.report_id = report.id
    line.category_id = attrs[:category_id].presence
    line.description = attrs[:description]
    line.spent_on = attrs[:spent_on].presence
    line.amount = attrs[:amount].presence || 0
    line.currency = attrs[:currency].presence
    line.receipt_no = attrs[:receipt_no]
    line.merchant = attrs[:merchant]
    line.project_id = attrs[:project_id].presence
    line.receipts = attrs[:receipts]
    line.amount_eur = WkExpenseRate.to_eur(line.amount, line.currency, line.spent_on || Date.current)
    if line.save
      WkExpenseClaimLine.rollup(report.id)
      flash[:notice] = l(:notice_successful_update)
    else
      flash[:error] = line.errors.full_messages.join('<br>')
    end
    redirect_to action: 'claim_lines', id: report.id
  end

  def claim_line_destroy
    line = WkExpenseClaimLine.find_by(:id => params[:id])
    report_id = line&.report_id
    line&.destroy
    WkExpenseClaimLine.rollup(report_id) if report_id.present?
    flash[:notice] = l(:notice_successful_delete)
    redirect_to action: 'claim_lines', id: report_id
  end

  # Records a reimbursement of a claim. The form carries an idempotency key so
  # a double submit records one payment, not two.
  def claim_payment
    report = WkExpenseReport.find_by(:id => params[:id])
    if report.nil?
      render_403
      return
    end
    attrs = param_hash(params[:payment])
    amount = attrs[:amount].to_f
    if amount <= 0 || amount > report.outstanding_now + 0.01
      flash[:error] = l(:error_wk_expense_payment_amount)
      redirect_to action: 'claim_show', id: report.id
      return
    end
    payment, created = report.record_payment!(attrs, User.current, params[:idempotency_key])
    if payment.persisted?
      if created
        WkHrAuditLog.record!('expense.payment_recorded', report.user,
                             { :claim => report.reference.presence || report.id, :amount => payment.amount.to_f,
                               :method => payment.payment_method, :paid_on => payment.paid_on.to_s })
        flash[:notice] = l(:notice_wk_expense_payment_recorded, :amount => payment.amount.to_f)
      else
        flash[:notice] = l(:notice_wk_expense_payment_already_recorded)
      end
    else
      flash[:error] = payment.errors.full_messages.join('<br>')
    end
    redirect_to action: 'claim_show', id: report.id
  end

  # Cancels a claim that has not been paid yet; the reason is kept.
  def claim_cancel
    report = WkExpenseReport.find_by(:id => params[:id])
    if report.nil?
      render_403
      return
    end
    if report.paid_total.to_f > 0
      flash[:error] = l(:error_wk_expense_cancel_paid)
      redirect_to action: 'claim_show', id: report.id
      return
    end
    reason = params[:reason].to_s.strip
    if reason.empty?
      flash[:error] = l(:error_wk_expense_cancel_reason)
      redirect_to action: 'claim_show', id: report.id
      return
    end
    report.cancel!(reason, User.current)
    WkHrAuditLog.record!('expense.claim_cancelled', report.user,
                         { :claim => report.reference.presence || report.id, :reason => reason })
    flash[:notice] = l(:notice_wk_expense_claim_cancelled)
    redirect_to action: 'claim_show', id: report.id
  end

  def claim_destroy
    WkExpenseReport.find_by(:id => params[:id])&.destroy
    flash[:notice] = l(:notice_successful_delete)
    redirect_to action: 'claims'
  end

  def advances
    @advances = WkExpenseAdvance.includes(:user).recent.limit(200).to_a
    @users = User.active.order(:firstname, :lastname).to_a
  end

  def advance_save
    advance = params[:id].present? ? WkExpenseAdvance.find_by(:id => params[:id]) : WkExpenseAdvance.new
    if advance.nil?
      render_403
      return
    end
    advance.user_id = params[:advance][:user_id].presence || User.current.id
    advance.purpose = params[:advance][:purpose]
    advance.amount = params[:advance][:amount].presence || 0
    advance.needed_on = params[:advance][:needed_on].presence
    advance.settle_by = params[:advance][:settle_by].presence
    advance.status = params[:advance][:status].presence || 'requested'
    if advance.save
      flash[:notice] = l(:notice_successful_update)
    else
      flash[:error] = advance.errors.full_messages.join('<br>')
    end
    redirect_to action: 'advances'
  end

  def advance_destroy
    WkExpenseAdvance.find_by(:id => params[:id])&.destroy
    flash[:notice] = l(:notice_successful_delete)
    redirect_to action: 'advances'
  end

  def finance
    @claims = WkExpenseReport.includes(:user).recent.limit(200).to_a
    @advances = WkExpenseAdvance.includes(:user).recent.limit(200).to_a
    @total_claims = WkExpenseReport.sum(:total).to_f
    @total_outstanding = WkExpenseReport.sum(:outstanding).to_f
    @total_advances = WkExpenseAdvance.sum(:amount).to_f
    @claims_to_pay = @claims.select { |c| c.status == 'approved' }
    @claims_in_approval = @claims.select { |c| c.status == 'submitted' }
    @policy_findings = WkExpenseReport.duplicate_findings
    @finding_counts = claim_finding_counts(@claims)
    @flagged_claims = @claims.select { |c| @finding_counts[c.id].to_i > 0 }
    # A claim carries no currency of its own: the currency sits on its lines,
    # and a claim without lines falls back to the plugin currency unit.
    line_currencies = WkExpenseClaimLine.where(:report_id => @claims.map(&:id)).pluck(:currency)
    @currency = line_currencies.map { |c| c.to_s.strip }.reject(&:blank?).first || currency_unit
    @spend_year = Date.current.year
    @spend_by_department = WkExpenseReport.approved_spend_by_department(@spend_year)
    @expense_reports = WkHrReport.all.select { |r| r.slug.start_with?('expense_') }
  end

  # The currency unit the expense form defaults to, from the locale.
  def currency_unit
    l('number.currency.format.unit')
  rescue StandardError
    '$'
  end

  private

  # Policy findings of every claim on the finance page: one entry per claim id.
  def claim_finding_counts(claims)
    return {} if claims.empty?
    policies = {}
    lines = WkExpenseClaimLine.where(:report_id => claims.map(&:id)).to_a.group_by(&:report_id)
    claims.each_with_object({}) do |claim, counts|
      policy = policies[claim.user_id] ||= WkExpensePolicy.resolve_for(claim.user)
      counts[claim.id] = Array(lines[claim.id]).count { |line| line.policy_finding(policy).present? }
    end
  end

  def load_policy_options
    @scope_options = WkExpensePolicy.scope_options
    @categories = WkExpenseCategory.order(:sort_order, :name).to_a
    @locations = WkLocation.order(:name).to_a
    @grades = WkCrmEnumeration.where(:enum_type => 'JG').order(:name).to_a
  end

  # Stores the rules grid of a policy: one row per category (or all categories).
  def save_policy_rules(policy)
    rows = params[:rules] || {}
    policy.rules.destroy_all
    rows.each_value do |attrs|
      next if attrs.blank?
      empty = %w[per_item_limit per_day_limit per_month_limit receipt_above per_diem_rate per_diem_country].all? { |k| attrs[k].blank? }
      next if empty
      rule = policy.rules.build
      rule.category_id = attrs[:category_id].presence
      rule.per_item_limit = attrs[:per_item_limit].presence
      rule.per_day_limit = attrs[:per_day_limit].presence
      rule.per_month_limit = attrs[:per_month_limit].presence
      rule.receipt_above = attrs[:receipt_above].presence
      rule.per_diem_rate = attrs[:per_diem_rate].presence
      rule.per_diem_country = attrs[:per_diem_country].presence
      rule.enforcement = WkExpensePolicyRule::ENFORCEMENTS.include?(attrs[:enforcement].to_s) ? attrs[:enforcement].to_s : 'warn'
      rule.save
    end
  end

  # A claim booked against an advance settles that advance once approved.
  def settle_advance(report)
    return if report.advance_id.blank?
    return unless %w[approved settled].include?(report.status.to_s)
    advance = WkExpenseAdvance.find_by(:id => report.advance_id)
    advance.update(:status => 'settled') if advance.present? && advance.status != 'settled'
  end

  def check_expense_admin_perm
    render_403 unless validateERPPermission('A_EMP') || validateERPPermission('M_BILL')
  end
end
