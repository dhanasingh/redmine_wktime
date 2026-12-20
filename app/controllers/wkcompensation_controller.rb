class WkcompensationController < WkbaseController
  menu_item :wkattendance
  include WktimeHelper

  before_action :require_login
  before_action :check_comp_perm
  before_action :check_comp_admin_perm, :only => [:component_save, :component_destroy, :load_example_components, :structure_save,
                                                  :structure_destroy, :revision_save, :revision_apply]

  def index
    @component_count = WkCompensationComponent.count
    @structure_count = WkCompensationStructure.count
    @revision_count = WkCompensationRevision.count
    @open_revisions = WkCompensationRevision.where(:status => %w[draft submitted]).includes(:employee, :structure).recent.to_a
    @countries = WkCompensationComponent.distinct.pluck(:country_code).compact
    @country = params[:country].presence
    @components = WkCompensationComponent.ordered.to_a
    @components = @components.select { |c| c.country_code == @country } if @country.present?
    @structures = WkCompensationStructure.order(:name).to_a
    @users = User.active.order(:firstname, :lastname).to_a
  end

  def components
    @components = WkCompensationComponent.ordered.to_a
    @countries = WkCompensationComponent.distinct.pluck(:country_code).compact
    @country = params[:country].presence
    @q = params[:q].to_s.strip
    @components = @components.select { |c| c.country_code == @country } if @country.present?
    if @q.present?
      needle = @q.downcase
      @components = @components.select { |c| c.code.to_s.downcase.include?(needle) || c.name.to_s.downcase.include?(needle) }
    end
  end

  # Loads a small, clearly labelled set of example pay components. Codes that
  # already exist are left untouched, so the action can be run more than once.
  def load_example_components
    examples = [
      { :code => 'BASIC', :name => 'Basic salary', :kind => 'earning', :calculation => 'fixed', :prorate => true, :sort_order => 1 },
      { :code => 'HOUSING', :name => 'Housing allowance', :kind => 'earning', :calculation => 'percent', :percent => 25, :percent_of => 'BASIC', :prorate => true, :sort_order => 2 },
      { :code => 'COMMUTE', :name => 'Commuting allowance', :kind => 'earning', :calculation => 'fixed', :default_amount => 100, :prorate => true, :sort_order => 3 },
      { :code => 'PENSION', :name => 'Pension (example)', :kind => 'deduction', :calculation => 'formula', :formula => 'round(BASIC * 3 / 100, 2)', :sort_order => 4 },
      { :code => 'HEALTH', :name => 'Health insurance (example)', :kind => 'deduction', :calculation => 'fixed', :default_amount => 150, :sort_order => 5 },
      { :code => 'TAX', :name => 'Income tax (example)', :kind => 'deduction', :calculation => 'percent', :percent => 15, :percent_of => 'gross', :sort_order => 6 },
      { :code => 'ER_PENSION', :name => 'Employer pension (example)', :kind => 'employer', :calculation => 'percent', :percent => 5, :percent_of => 'BASIC', :sort_order => 7 },
      { :code => 'UNPAID', :name => 'Unpaid leave', :kind => 'earning', :calculation => 'formula', :formula => '-round(BASIC / 21 * unpaid_leave_days, 2)', :sort_order => 8 }
    ]
    created = 0
    examples.each do |attrs|
      next if WkCompensationComponent.exists?(:code => attrs[:code])
      created += 1 if WkCompensationComponent.create(attrs.merge(:status => 'active'))
    end
    flash[:notice] = l(:notice_wk_example_components_loaded, :created => created)
    redirect_to action: 'components'
  end

  def component_edit
    @component = params[:id].present? ? WkCompensationComponent.find_by(:id => params[:id]) : WkCompensationComponent.new
    if @component.nil?
      render_403
      return
    end
  end

  def component_save
    component = params[:id].present? ? WkCompensationComponent.find_by(:id => params[:id]) : WkCompensationComponent.new
    if component.nil?
      render_403
      return
    end
    attrs = params[:component] || {}
    component.code = attrs[:code]
    component.name = attrs[:name]
    component.kind = attrs[:kind].presence || 'earning'
    component.calculation = attrs[:calculation].presence || 'fixed'
    component.default_amount = attrs[:default_amount].presence
    component.percent = attrs[:percent].presence
    component.percent_of = attrs[:percent_of]
    component.formula = attrs[:formula]
    component.input_code = attrs[:input_code]
    component.rate = attrs[:rate].presence
    component.labels = attrs[:labels]
    component.rounding = attrs[:rounding].presence || 'none'
    component.rounding_precision = attrs[:rounding_precision].presence || 2
    component.sort_order = attrs[:sort_order].presence || 0
    component.country_code = attrs[:country_code].presence
    component.effective_from = attrs[:effective_from].presence
    component.valid_to = attrs[:valid_to].presence
    component.tags = attrs[:tags].presence
    component.status = attrs[:status].presence || 'active'
    component.note = attrs[:note]
    component.prorate = attrs[:prorate].to_s == '1'
    component.recurring = attrs[:recurring].to_s == '1'
    if component.save
      flash[:notice] = l(:notice_successful_update)
      redirect_to action: 'components'
    else
      flash[:error] = component.errors.full_messages.join('<br>')
      @component = component
      render :component_edit
    end
  end

  def component_destroy
    component = WkCompensationComponent.find_by(:id => params[:id])
    if component.nil?
      flash[:error] = l(:notice_not_authorized)
    elsif WkCompensationStructureLine.where(:component_id => component.id).exists?
      flash[:error] = l(:error_wk_comp_component_in_use)
    else
      component.destroy
      flash[:notice] = l(:notice_successful_delete)
    end
    redirect_to action: 'components'
  end

  def structures
    @structures = WkCompensationStructure.order(:name).to_a
  end

  def structure_edit
    @structure = params[:id].present? ? WkCompensationStructure.find_by(:id => params[:id]) : WkCompensationStructure.new
    if @structure.nil?
      render_403
      return
    end
    @components = WkCompensationComponent.ordered.to_a
    @lines_by_component = @structure.lines.index_by(&:component_id)
  end

  def structure_save
    structure = params[:id].present? ? WkCompensationStructure.find_by(:id => params[:id]) : WkCompensationStructure.new
    if structure.nil?
      render_403
      return
    end
    attrs = params[:structure] || {}
    structure.code = attrs[:code]
    structure.name = attrs[:name]
    structure.currency = attrs[:currency].presence || 'EUR'
    structure.country_code = attrs[:country_code].presence
    structure.status = attrs[:status].presence || 'active'
    structure.description = attrs[:description]
    if structure.save
      save_structure_lines(structure)
      flash[:notice] = l(:notice_successful_update)
      redirect_to action: 'structures'
    else
      flash[:error] = structure.errors.full_messages.join('<br>')
      @structure = structure
      @components = WkCompensationComponent.ordered.to_a
      @lines_by_component = @structure.lines.index_by(&:component_id)
      render :structure_edit
    end
  end

  def structure_destroy
    WkCompensationStructure.find_by(:id => params[:id])&.destroy
    flash[:notice] = l(:notice_successful_delete)
    redirect_to action: 'structures'
  end

  def employees
    if params[:employee_id].present?
      redirect_to action: 'employee_revisions', employee_id: params[:employee_id]
      return
    end
    @users = User.active.order(:firstname, :lastname).to_a
    @revisions = WkCompensationRevision.includes(:structure).recent.limit(200).to_a
    @current = {}
    @revisions.each { |r| @current[r.employee_id] ||= r }
  end

  def employee_revisions
    @user = User.find_by(:id => params[:employee_id])
    if @user.nil?
      render_403
      return
    end
    @revisions = WkCompensationRevision.where(:employee_id => @user.id).recent.to_a
    @structures = WkCompensationStructure.where(:status => 'active').order(:name).to_a
    @groups = WkPayrollGroup.active.order(:name).to_a
    @preview = build_pay_preview(@revisions.detect { |r| r.structure_id.present? })
  end

  def revision_save
    user = User.find_by(:id => params[:employee_id])
    if user.nil?
      render_403
      return
    end
    attrs = params[:revision] || {}
    revision = WkCompensationRevision.new
    revision.employee_id = user.id
    revision.effective_from = attrs[:effective_from].presence
    revision.pay_basis = attrs[:pay_basis].presence || 'monthly'
    revision.base_amount = attrs[:base_amount].presence
    revision.currency = attrs[:currency].presence || 'EUR'
    revision.hours_per_period = attrs[:hours_per_period].presence
    revision.structure_id = attrs[:structure_id].presence
    revision.payroll_group_id = attrs[:group_id].presence
    revision.reason_code = attrs[:reason_code]
    revision.justification = attrs[:justification]
    revision.status = 'draft'
    revision.created_by_user_id = User.current.id
    if revision.save
      flash[:notice] = l(:notice_successful_update)
    else
      flash[:error] = revision.errors.full_messages.join('<br>')
    end
    redirect_to action: 'employee_revisions', employee_id: user.id
  end

  def revisions
    @status = params[:status].presence
    scope = WkCompensationRevision.includes(:employee, :structure).recent
    scope = scope.where(:status => @status) if @status.present?
    @revisions = scope.limit(200).to_a
  end

  # Writes an approved revision into the salary table (basic pay component) and
  # marks the revision as applied.
  def revision_apply
    revision = WkCompensationRevision.find_by(:id => params[:id])
    if revision.nil?
      render_403
      return
    end
    unless revision.status == 'approved'
      flash[:error] = l(:error_wk_comp_revision_not_approved)
      redirect_to action: 'revisions'
      return
    end
    component = WkSalaryComponents.where(:component_type => 'b').order(:id).first
    if component.nil?
      flash[:error] = l(:error_wk_comp_no_basic_component)
      redirect_to action: 'revisions'
      return
    end
    WkSalary.create(:user_id => revision.employee_id, :salary_component_id => component.id,
                    :amount => revision.base_amount, :salary_date => revision.effective_from,
                    :currency => revision.currency)
    revision.update(:status => 'applied')
    flash[:notice] = l(:notice_wk_comp_revision_applied)
    redirect_to action: 'revisions'
  end

  def revision_decide
    revision = WkCompensationRevision.find_by(:id => params[:id])
    if revision.nil?
      render_403
      return
    end
    decision = params[:decision].to_s
    unless %w[approved rejected submitted].include?(decision)
      flash[:error] = l(:notice_not_authorized)
      redirect_to action: 'revisions'
      return
    end
    revision.update(:status => decision)
    flash[:notice] = l(:notice_successful_update)
    redirect_to action: 'revisions'
  end

  private

  # Runs every component of the structure the employee is on against the base
  # amount of the latest revision, honouring percent_of, input codes, proration
  # and the rounding settings of each component.
  def build_pay_preview(revision)
    return nil if revision.nil? || revision.structure.nil?
    lines = WkCompensationStructureLine.where(:structure_id => revision.structure_id).order(:sort_order, :id).to_a
    fte = WkUser.where(:user_id => revision.employee_id).pluck(:fte).first.to_f
    fte = 1.0 if fte <= 0
    inputs = {}
    base = revision.base_amount.to_f
    gross = base
    deductions = 0.0
    rows = [['BASE', I18n.t(:label_wk_comp_base_amount), 'earning', base]]
    lines.each do |line|
      component = line.component
      next if component.nil?
      next if line.use == 'no'
      amount = component.amount_for(revision.base_amount, inputs, gross, fte)
      next if amount.nil?
      inputs[component.code.to_s] = amount
      if component.kind == 'deduction'
        deductions += amount
      else
        gross += amount
      end
      rows << [component.code, component.name, component.kind, amount]
    end
    { :rows => rows, :gross => gross, :net => gross - deductions, :fte => fte, :revision => revision }
  end

  def check_comp_perm
    render_403 unless validateERPPermission('A_EMP') || validateERPPermission('A_ATTEND') || validateERPPermission('M_BILL')
  end

  def check_comp_admin_perm
    render_403 unless validateERPPermission('A_EMP')
  end

  def save_structure_lines(structure)
    raw = params[:lines]
    return if raw.blank?
    structure.lines.destroy_all
    position = 0
    raw.each_value do |line|
      next if line[:component_id].blank?
      next unless %w[1 yes].include?(line[:use].to_s)
      position += 1
      structure.lines.create(:component_id => line[:component_id], :use => 'yes',
                             :amount => line[:amount].presence, :percent => line[:percent].presence,
                             :formula => line[:formula], :sort_order => position)
    end
  end
end
