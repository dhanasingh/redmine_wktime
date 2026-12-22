class WkperformanceController < WkbaseController
  menu_item :wkattendance
  include WktimeHelper

  before_action :require_login
  before_action :check_perf_perm
  before_action :check_perf_admin_perm, :only => [:cycle_new, :cycle_edit, :cycle_save, :cycle_destroy,
                                                 :cycle_complete, :cycle_cancel, :template_save, :template_destroy,
                                                 :template_standard, :plan_new, :plan_edit, :plan_save, :plan_destroy,
                                                 :plan_objective_status, :plan_add_checkpoint, :plan_extend, :plan_close,
                                                 :plan_cancel, :recommendation_save, :recommendation_destroy,
                                                 :review_reassign]

  def index
    @plan_entry = params[:p_tab].presence || 'my'
    @is_admin = validateERPPermission('A_EMP')
    @cycle_count = WkPerformanceCycle.count
    @template_count = WkPerformanceTemplate.count
    @goal_count = WkPerformanceGoal.count
    @my_goal_count = WkPerformanceGoal.where(:employee_id => User.current.id).count
    @plan_count = WkPerformancePlan.count
    @open_review_count = WkPerformanceReview.where.not(:status => 'draft').count
    @reviews_to_write = WkPerformanceReview.where(:reviewer_id => User.current.id).includes(:employee, :cycle).recent.limit(50).to_a
    @my_reviews = WkPerformanceReview.where(:employee_id => User.current.id).includes(:cycle, :reviewer).recent.limit(50).to_a
    @my_goals = WkPerformanceGoal.where(:employee_id => User.current.id).recent.limit(50).to_a
  end

  def cycles
    @cycles = WkPerformanceCycle.order(:starts_on => :desc, :id => :desc).to_a
    @review_counts = WkPerformanceReview.group(:cycle_id).count
    @assessed_counts = WkPerformanceReview.where.not(:rating => nil).group(:cycle_id).count
  end

  def cycle
    @cycle = WkPerformanceCycle.find_by(:id => params[:id])
    if @cycle.nil?
      render_403
      return
    end
    @reviews = WkPerformanceReview.where(:cycle_id => @cycle.id).includes(:employee, :reviewer).to_a
    @employees = User.active.order(:firstname, :lastname).to_a
    @templates = WkPerformanceTemplate.active.order(:name).to_a
  end

  def cycle_new
    @cycle = WkPerformanceCycle.new(:kind => 'annual', :status => 'draft', :kpi_weight => 0,
                                    :competency_weight => 100, :score_cap => 1.2, :score_rounding => 'nearest',
                                    :feedback_anonymity => 'employee', :feedback_min_responses => 1,
                                    :feedback_relations => 'peer', :include_subdepartments => true)
    load_cycle_options
    render :cycle_form
  end

  def cycle_edit
    @cycle = WkPerformanceCycle.find_by(:id => params[:id])
    if @cycle.nil?
      render_403
      return
    end
    load_cycle_options
    render :cycle_form
  end

  def cycle_save
    cycle = params[:id].present? ? WkPerformanceCycle.find_by(:id => params[:id]) : WkPerformanceCycle.new
    if cycle.nil?
      render_403
      return
    end
    attrs = params[:cycle] || {}
    cycle.name = attrs[:name]
    cycle.description = attrs[:description]
    cycle.template_id = attrs[:template_id].presence
    cycle.kind = WkPerformanceCycle::KINDS.include?(attrs[:kind].to_s) ? attrs[:kind].to_s : 'annual'
    cycle.starts_on = attrs[:period_start].presence || attrs[:starts_on].presence
    cycle.ends_on = attrs[:period_end].presence || attrs[:ends_on].presence
    cycle.self_due_on = attrs[:self_due_on].presence
    cycle.manager_due_on = attrs[:manager_due_on].presence
    cycle.dept_head_due_on = attrs[:dept_head_due_on].presence
    cycle.calibration_due_on = attrs[:calibration_due_on].presence
    cycle.final_due_on = attrs[:final_due_on].presence
    cycle.dept_head_review = attrs[:dept_head_review].to_s == '1'
    cycle.require_final_approval = attrs[:require_final_approval].to_s == '1'
    cycle.kpi_weight = attrs[:kpi_weight].presence || 0
    cycle.competency_weight = attrs[:competency_weight].presence || 100
    cycle.score_cap = attrs[:score_cap].presence || 1.2
    cycle.score_rounding = WkPerformanceCycle::ROUNDINGS.include?(attrs[:score_rounding].to_s) ? attrs[:score_rounding].to_s : 'nearest'
    relations = Array(attrs[:feedback_relations]).reject(&:blank?)
    cycle.feedback_relations = relations.join(',')
    cycle.feedback_anonymity = WkPerformanceCycle::ANONYMITY.include?(attrs[:feedback_anonymity].to_s) ? attrs[:feedback_anonymity].to_s : 'employee'
    cycle.feedback_min_responses = attrs[:feedback_min_responses].presence || 1
    cycle.department_ids = Array(attrs[:department_ids]).reject(&:blank?).join(',')
    cycle.include_subdepartments = attrs[:include_subdepartments].to_s != '0'
    cycle.location_id = attrs[:location_id].presence
    cycle.employment_type = attrs[:employment_type].presence
    cycle.hired_before = attrs[:hired_before].presence
    cycle.status = attrs[:status].presence || (cycle.persisted? ? cycle.status : 'draft')
    if cycle.save
      WkHrAuditLog.record!('performance.cycle_saved', nil, { :cycle => cycle.id })
      flash[:notice] = l(:notice_successful_update)
      redirect_to action: 'cycle', id: cycle.id
    else
      flash[:error] = cycle.errors.full_messages.join('<br>')
      @cycle = cycle
      load_cycle_options
      render :cycle_form
    end
  end

  # The review of one cycle is completed and shared with its employees.
  def cycle_complete
    cycle = WkPerformanceCycle.find_by(:id => params[:id])
    if cycle.nil?
      render_403
      return
    end
    count = cycle.reviews.where(:status => 'draft').update_all(:status => 'submitted')
    flash[:notice] = l(:notice_wk_perf_cycle_completed, :count => count)
    redirect_to action: 'cycle', id: cycle.id
  end

  def cycle_cancel
    cycle = WkPerformanceCycle.find_by(:id => params[:id])
    if cycle.nil?
      render_403
      return
    end
    cycle.update(:status => 'closed')
    flash[:notice] = l(:notice_successful_update)
    redirect_to action: 'cycle', id: cycle.id
  end

  def cycle_destroy
    WkPerformanceCycle.find_by(:id => params[:id])&.destroy
    flash[:notice] = l(:notice_successful_delete)
    redirect_to action: 'cycles'
  end

  # Adds the review kinds the chosen template asks for: self assessment,
  # manager assessment and, when peers are requested, one review per peer
  # taken from the employee groups.
  def review_add
    cycle = WkPerformanceCycle.find_by(:id => params[:cycle_id])
    employee = User.find_by(:id => params[:employee_id])
    if cycle.nil? || employee.nil?
      render_403
      return
    end
    template = WkPerformanceTemplate.find_by(:id => params[:template_id])
    targets = review_targets(employee, template)
    if targets.empty?
      flash[:error] = l(:error_wk_perf_no_review_kind)
      redirect_to action: 'cycle', id: cycle.id
      return
    end
    created = 0
    errors = []
    targets.each do |kind, reviewer_id|
      review = WkPerformanceReview.find_or_initialize_by(:cycle_id => cycle.id, :employee_id => employee.id,
                                                         :kind => kind, :reviewer_id => reviewer_id)
      next unless review.new_record?
      review.template_id = template.present? ? template.id : params[:template_id].presence
      review.status = 'draft'
      if review.save
        created += 1
      else
        errors << review.errors.full_messages.join(', ')
      end
    end
    if errors.empty?
      flash[:notice] = l(:notice_wk_perf_reviews_added, :count => created)
    else
      flash[:error] = errors.join('<br>')
    end
    redirect_to action: 'cycle', id: cycle.id
  end

  def reviews
    scope = WkPerformanceReview.includes(:employee, :reviewer, :cycle).recent
    unless validateERPPermission('A_EMP')
      scope = scope.where(:employee_id => User.current.id).or(scope.where(:reviewer_id => User.current.id))
    end
    @reviews = scope.limit(200).to_a
  end

  def review
    @review = WkPerformanceReview.find_by(:id => params[:id])
    if @review.nil?
      render_403
      return
    end
    unless @review.employee_id == User.current.id || @review.reviewer_id == User.current.id || validateERPPermission('A_EMP')
      render_403
      return
    end
    @questions = @review.template.present? ? @review.template.questions.to_a : []
    @answers = @review.answers.index_by(&:question_id)
    @cycle = @review.cycle
    @peers = @review.cycle.present? ? @review.cycle.reviews.where(:kind => 'peer').includes(:reviewer).to_a : []
    @employees = User.active.order(:firstname, :lastname).to_a
    @goals = WkPerformanceGoal.where(:employee_id => @review.employee_id).order(:id).to_a
    @rating_options = @review.template.present? ? @review.template.rating_options : WkPerformanceTemplate.default_rating_options
  end

  def review_save
    review = WkPerformanceReview.find_by(:id => params[:id])
    if review.nil?
      render_403
      return
    end
    unless review.employee_id == User.current.id || review.reviewer_id == User.current.id || validateERPPermission('A_EMP')
      render_403
      return
    end

    attrs = params[:review] || {}
    assessment = attrs[:assessment] || {}
    WkPerformanceReview::ASSESSMENT_FIELDS.each do |field|
      review.send("#{field}=", assessment[field]) if assessment.key?(field)
    end
    review.rating = attrs[:rating].presence if attrs.key?(:rating)
    review.due_on = attrs[:due_on].presence if attrs.key?(:due_on)

    answers = attrs[:answers] || {}
    answers.each do |question_id, values|
      answer = review.answers.find_or_initialize_by(:question_id => question_id.to_i)
      answer.prompt = WkPerformanceTemplateQuestion.where(:id => question_id.to_i).pluck(:prompt).first
      answer.text = values[:text]
      answer.save
    end

    review.status = params[:submit].present? ? 'submitted' : review.status
    review.submitted_at = Time.current if params[:submit].present?
    review.score = review.computed_score if review.answers.any? || review.rating.present?
    if review.save
      flash[:notice] = l(:notice_successful_update)
    else
      flash[:error] = review.errors.full_messages.join('<br>')
    end
    redirect_to action: 'review', id: review.id
  end

  # The employee's own self-assessment: the answers of the self review, saved
  # without changing the status (Submit stays on review_save).
  def review_self
    review = WkPerformanceReview.find_by(:id => params[:id])
    if review.nil?
      render_403
      return
    end
    unless review.employee_id == User.current.id || validateERPPermission('A_EMP')
      render_403
      return
    end
    attrs = params[:review] || {}
    (attrs[:answers] || {}).each do |question_id, values|
      answer = review.answers.find_or_initialize_by(:question_id => question_id.to_i)
      answer.prompt = WkPerformanceTemplateQuestion.where(:id => question_id.to_i).pluck(:prompt).first
      answer.text = values[:text]
      answer.save
    end
    review.score = review.computed_score if review.answers.any? || review.rating.present?
    if review.save
      flash[:notice] = l(:notice_successful_update)
    else
      flash[:error] = review.errors.full_messages.join('<br>')
    end
    redirect_to action: 'review', id: review.id
  end

  # A supporting file of a review: a Redmine attachment on the review, so the
  # review keeps its files when other questions change.
  def review_add_attachment
    review = WkPerformanceReview.find_by(:id => params[:id])
    if review.nil?
      render_403
      return
    end
    unless review.employee_id == User.current.id || review.reviewer_id == User.current.id || validateERPPermission('A_EMP')
      render_403
      return
    end
    uploaded = params[:file]
    if !uploaded.respond_to?(:original_filename)
      flash[:error] = l(:error_wk_perf_no_file)
      redirect_to action: 'review', id: review.id
      return
    end
    attachment = Attachment.new(:file => uploaded, :author => User.current, :filename => uploaded.original_filename)
    attachment.container_type = 'WkPerformanceReview'
    attachment.container_id = review.id
    if attachment.save
      WkHrAuditLog.record!('performance.attachment_added', review.employee,
                           { :review => review.id, :file => attachment.filename })
      flash[:notice] = l(:notice_successful_update)
    else
      flash[:error] = attachment.errors.full_messages.join('<br>')
    end
    redirect_to action: 'review', id: review.id
  end

  # Downloads a supporting file of the review.
  def review_attachment
    review = WkPerformanceReview.find_by(:id => params[:id])
    attachment = review.present? ? review.attachments.find_by(:id => params[:attachment_id]) : nil
    if attachment.nil?
      render_404
      return
    end
    unless review.employee_id == User.current.id || review.reviewer_id == User.current.id || validateERPPermission('A_EMP')
      render_403
      return
    end
    send_file(attachment.diskfile, :filename => attachment.filename, :type => attachment.content_type.to_s)
  end

  # Gives the review to another reviewer.
  def review_reassign
    review = WkPerformanceReview.find_by(:id => params[:id])
    if review.nil?
      render_403
      return
    end
    reviewer = User.find_by(:id => params[:reviewer_employee_id])
    review.reviewer_id = reviewer.present? ? reviewer.id : nil
    if review.save
      flash[:notice] = l(:notice_successful_update)
    else
      flash[:error] = review.errors.full_messages.join('<br>')
    end
    redirect_to action: 'review', id: review.id
  end

  # Asks a colleague for feedback: one peer review in the same cycle.
  def review_request_feedback
    review = WkPerformanceReview.find_by(:id => params[:id])
    if review.nil?
      render_403
      return
    end
    peer = User.find_by(:id => params[:peer_id])
    if peer.nil? || peer.id == review.employee_id
      flash[:error] = l(:notice_not_authorized)
      redirect_to action: 'review', id: review.id
      return
    end
    peer_review = WkPerformanceReview.find_or_initialize_by(:cycle_id => review.cycle_id, :employee_id => review.employee_id,
                                                            :kind => 'peer', :reviewer_id => peer.id)
    peer_review.template_id = review.template_id
    peer_review.status = 'draft'
    peer_review.due_on = review.due_on
    if peer_review.save
      flash[:notice] = l(:notice_wk_perf_feedback_requested)
    else
      flash[:error] = peer_review.errors.full_messages.join('<br>')
    end
    redirect_to action: 'review', id: review.id
  end

  def goals
    scope = WkPerformanceGoal.includes(:employee).recent
    scope = scope.where(:employee_id => User.current.id) unless validateERPPermission('A_EMP')
    @goals = scope.limit(200).to_a
    @is_admin = validateERPPermission('A_EMP')
    @team = User.active.where(:parent_id => User.current.id).order(:firstname, :lastname).to_a
    @dept_goals = WkPerformanceGoal.where(:goal_scope => %w[team department organization]).includes(:employee).recent.limit(50).to_a
  end

  def goal
    @goal = WkPerformanceGoal.find_by(:id => params[:id])
    if @goal.nil?
      render_403
      return
    end
    @checkins = @goal.checkins.recent.limit(50).to_a
  end

  def goal_edit
    @goal = params[:id].present? ? WkPerformanceGoal.find_by(:id => params[:id]) : WkPerformanceGoal.new(:employee_id => User.current.id)
    if @goal.nil?
      render_403
      return
    end
    load_goal_options
  end

  def goal_save
    goal = params[:id].present? ? WkPerformanceGoal.find_by(:id => params[:id]) : WkPerformanceGoal.new
    if goal.nil?
      render_403
      return
    end
    attrs = params[:goal] || {}
    goal.employee_id = attrs[:employee_id].presence || User.current.id
    goal.department_id = attrs[:department_id].presence
    goal.cycle_id = attrs[:cycle_id].presence
    goal.parent_goal_id = attrs[:parent_goal_id].presence
    goal.title = attrs[:title]
    goal.description = attrs[:description]
    goal.goal_scope = attrs[:goal_scope].presence || 'employee'
    goal.target = attrs[:target]
    goal.measurement_method = attrs[:measurement_method]
    goal.target_value = attrs[:target_value].presence
    goal.actual_value = attrs[:actual_value].presence
    goal.unit = attrs[:unit]
    goal.weightage = attrs[:weightage].presence
    goal.period_start = attrs[:period_start].presence
    goal.period_end = attrs[:period_end].presence
    goal.manager_feedback = attrs[:manager_feedback]
    if goal.save
      WkPerformanceGoal.rollup_parent!(goal.parent_goal_id) if goal.parent_goal_id.present?
      flash[:notice] = l(:notice_successful_update)
      redirect_to action: 'goal', id: goal.id
    else
      flash[:error] = goal.errors.full_messages.join('<br>')
      @goal = goal
      load_goal_options
      render :goal_edit
    end
  end

  def goal_checkin
    goal = WkPerformanceGoal.find_by(:id => params[:id])
    if goal.nil?
      render_403
      return
    end
    attrs = params[:checkin] || {}
    goal.checkins.create(:progress => attrs[:progress].presence, :status => attrs[:status].presence,
                         :note => attrs[:note], :user_id => User.current.id)
    goal.update(:progress => attrs[:progress].presence || goal.progress,
                :status => attrs[:status].presence || goal.status)
    WkPerformanceGoal.rollup_parent!(goal.parent_goal_id) if goal.parent_goal_id.present?
    flash[:notice] = l(:notice_successful_update)
    redirect_to action: 'goal', id: goal.id
  end

  def templates
    @templates = WkPerformanceTemplate.includes(:questions).order(:name).to_a
  end

  # Adds the scraped standard competency form (with its competency questions).
  def template_standard
    template = WkPerformanceTemplate.find_or_initialize_by(:name => l(:label_wk_standard_competency_form))
    template.description = l(:label_wk_standard_competency_form_hint)
    template.max_rating = 5
    template.include_self = true
    template.include_manager = true
    template.active = true
    if template.save
      if template.questions.empty?
        [l(:label_wk_competency_question_goals), l(:label_wk_competency_question_collaboration),
         l(:label_wk_competency_question_quality), l(:label_wk_competency_question_growth)].each_with_index do |prompt, index|
          template.questions.create(:prompt => prompt, :position => index + 1, :kind => 'rating')
        end
      end
      flash[:notice] = l(:notice_successful_create)
    else
      flash[:error] = template.errors.full_messages.join('<br>')
    end
    redirect_to action: 'templates'
  end

  def template_edit
    @template = params[:id].present? ? WkPerformanceTemplate.find_by(:id => params[:id]) : WkPerformanceTemplate.new
    if @template.nil?
      render_403
      return
    end
    @template.questions.build if @template.questions.empty?
  end

  def template_save
    template = params[:id].present? ? WkPerformanceTemplate.find_by(:id => params[:id]) : WkPerformanceTemplate.new
    if template.nil?
      render_403
      return
    end
    attrs = params[:template] || {}
    template.name = attrs[:name]
    template.description = attrs[:description]
    template.max_rating = attrs[:max_rating].presence || 5
    template.rating_labels = attrs[:rating_labels]
    template.include_self = attrs[:include_self].to_s == '1'
    template.include_manager = attrs[:include_manager].to_s == '1'
    template.include_peers = attrs[:include_peers].to_s == '1'

    if template.save
      save_template_questions(template)
      flash[:notice] = l(:notice_successful_update)
      redirect_to action: 'templates'
    else
      flash[:error] = template.errors.full_messages.join('<br>')
      @template = template
      render :template_edit
    end
  end

  def template_destroy
    WkPerformanceTemplate.find_by(:id => params[:id])&.destroy
    flash[:notice] = l(:notice_successful_delete)
    redirect_to action: 'templates'
  end

  # One improvement plan with its objectives, review dates and actions.
  def plan_show
    @plan = WkPerformancePlan.includes(:employee, :objectives, :checkpoints).find_by(:id => params[:id])
    if @plan.nil?
      render_404
      return
    end
    @objects = @plan.objectives.to_a
    @checkpoints = @plan.checkpoints.to_a
  end

  def plan_objective_status
    objective = WkPerformancePlanObjective.find_by(:id => params[:id])
    if objective.nil?
      render_404
      return
    end
    status = params[:status].to_s
    objective.update(:status => WkPerformancePlanObjective::STATUSES.include?(status) ? status : 'open')
    flash[:notice] = l(:notice_successful_update)
    redirect_to action: 'plan_show', id: objective.plan_id
  end

  def plan_add_checkpoint
    plan = WkPerformancePlan.find_by(:id => params[:id])
    if plan.nil?
      render_404
      return
    end
    attrs = params[:checkpoint] || {}
    checkpoint = plan.checkpoints.new(:review_on => attrs[:review_on].presence, :note => attrs[:note])
    if checkpoint.review_on.present? && checkpoint.save
      flash[:notice] = l(:notice_successful_create)
    else
      flash[:error] = l(:notice_not_authorized)
    end
    redirect_to action: 'plan_show', id: plan.id
  end

  def plan_extend
    plan = WkPerformancePlan.find_by(:id => params[:id])
    if plan.nil?
      render_404
      return
    end
    plan.end_on = params[:end_on] if params[:end_on].present?
    plan.period_end = params[:end_on] if params[:end_on].present?
    plan.extend_note = params[:note]
    plan.save
    flash[:notice] = l(:notice_successful_update)
    redirect_to action: 'plan_show', id: plan.id
  end

  def plan_close
    plan = WkPerformancePlan.find_by(:id => params[:id])
    if plan.nil?
      render_404
      return
    end
    outcome = params[:outcome].to_s
    plan.outcome = WkPerformancePlan::OUTCOMES.include?(outcome) ? outcome : 'successful'
    plan.close_note = params[:note]
    plan.status = 'completed'
    plan.save
    flash[:notice] = l(:notice_successful_update)
    redirect_to action: 'plan_show', id: plan.id
  end

  def plan_cancel
    plan = WkPerformancePlan.find_by(:id => params[:id])
    if plan.nil?
      render_404
      return
    end
    plan.update(:status => 'cancelled')
    flash[:notice] = l(:notice_successful_update)
    redirect_to action: 'plan_show', id: plan.id
  end

  def plans
    @status = params[:status].presence
    @plans = WkPerformancePlan.includes(:employee).order(:id => :desc).limit(200).to_a
    @plans = @plans.select { |p| p.status == @status } if @status.present?
    @users = User.active.order(:firstname, :lastname).to_a
  end

  def plan_new
    @plan = WkPerformancePlan.new(:status => 'active', :start_on => Date.current, :end_on => Date.current + 90)
    load_plan_options
    render :plan_form
  end

  def plan_edit
    @plan = WkPerformancePlan.includes(:objectives).find_by(:id => params[:id])
    if @plan.nil?
      render_404
      return
    end
    load_plan_options
    render :plan_form
  end

  def plan_save
    plan = params[:id].present? ? WkPerformancePlan.find_by(:id => params[:id]) : WkPerformancePlan.new
    if plan.nil?
      render_403
      return
    end
    attrs = params[:plan] || {}
    plan.employee_id = attrs[:employee_id].presence || User.current.id
    plan.manager_employee_id = attrs[:manager_employee_id].presence
    plan.title = attrs[:title]
    plan.reason = attrs[:reason]
    plan.start_on = attrs[:start_on].presence
    plan.end_on = attrs[:end_on].presence
    plan.period_start = attrs[:start_on].presence || attrs[:period_start].presence
    plan.period_end = attrs[:end_on].presence || attrs[:period_end].presence
    plan.objectives_total = attrs[:objectives_total].presence || 0
    plan.objectives_met = attrs[:objectives_met].presence || 0
    plan.status = attrs[:status].presence || 'active'
    plan.notes = attrs[:notes]
    if plan.save
      save_plan_objectives(plan, attrs[:objectives])
      flash[:notice] = l(:notice_successful_update)
    else
      flash[:error] = plan.errors.full_messages.join('<br>')
    end
    redirect_to action: 'plans'
  end

  # One objective per row of the plan form; an empty row is removed.
  def save_plan_objectives(plan, rows)
    return if rows.blank?
    keys = rows.respond_to?(:keys) ? rows.keys : []
    keys.each do |key|
      row = rows[key]
      objective = WkPerformancePlanObjective.find_or_initialize_by(:plan_id => plan.id,
                                                                   :position => key.to_i + 1)
      if row[:title].blank? && row[:success_criteria].blank? && row[:due_on].blank?
        objective.destroy if objective.persisted?
        next
      end
      objective.title = row[:title]
      objective.success_criteria = row[:success_criteria]
      objective.due_on = row[:due_on].presence
      objective.save
    end
  end

  def plan_destroy
    WkPerformancePlan.find_by(:id => params[:id])&.destroy
    flash[:notice] = l(:notice_successful_delete)
    redirect_to action: 'plans'
  end

  def recommendations
    @recommendations = WkPerformanceRecommendation.includes(:employee, :cycle).order(:id => :desc).limit(200).to_a
    @users = User.active.order(:firstname, :lastname).to_a
    @cycles = WkPerformanceCycle.order(:starts_on => :desc).to_a
  end

  def recommendation_save
    rec = params[:id].present? ? WkPerformanceRecommendation.find_by(:id => params[:id]) : WkPerformanceRecommendation.new
    if rec.nil?
      render_403
      return
    end
    rec.employee_id = params[:recommendation][:employee_id].presence || User.current.id
    rec.cycle_id = params[:recommendation][:cycle_id].presence
    rec.outcome = params[:recommendation][:outcome].presence || 'none'
    rec.notes = params[:recommendation][:notes]
    rec.status = params[:recommendation][:status].presence || 'draft'
    rec.created_by_user_id = User.current.id if rec.new_record?
    if rec.save
      flash[:notice] = l(:notice_successful_update)
    else
      flash[:error] = rec.errors.full_messages.join('<br>')
    end
    redirect_to action: 'recommendations'
  end

  def recommendation_destroy
    WkPerformanceRecommendation.find_by(:id => params[:id])&.destroy
    flash[:notice] = l(:notice_successful_delete)
    redirect_to action: 'recommendations'
  end

  private

  def review_targets(employee, template)
    kinds = template.present? ? template.review_kinds : %w[self manager]
    targets = []
    targets << ['self', employee.id] if kinds.include?('self')
    targets << ['manager', employee.parent_id || User.current.id] if kinds.include?('manager')
    if kinds.include?('peer')
      peer_reviewer_ids(employee).each { |peer_id| targets << ['peer', peer_id] }
    end
    targets
  end

  def peer_reviewer_ids(employee)
    group_ids = employee.groups.to_a.map(&:id)
    return [] if group_ids.empty?
    ids = Group.where(:id => group_ids).to_a.flat_map { |g| g.users.pluck(:id) }.uniq - [employee.id]
    User.active.where(:id => ids).order(:id).pluck(:id)
  end

  def check_perf_perm
    render_403 unless validateERPPermission('A_EMP') || validateERPPermission('A_ATTEND') || validateERPPermission('V_REPORT')
  end

  def check_perf_admin_perm
    render_403 unless validateERPPermission('A_EMP')
  end

  def load_cycle_options
    @templates = WkPerformanceTemplate.order(:name).to_a
    @departments = WkCrmEnumeration.where(:enum_type => 'DP').order(:name).to_a
    @locations = WkLocation.order(:name).to_a
    @employment_types = WkUser::EMPLOYMENT_TYPES
  end

  def load_plan_options
    @users = User.active.order(:firstname, :lastname).to_a
  end

  def load_goal_options
    @users = User.active.order(:firstname, :lastname).to_a
    @departments = WkCrmEnumeration.where(:enum_type => 'DP').order(:name).to_a
    @cycles = WkPerformanceCycle.order(:starts_on => :desc).to_a
    @parent_goals = WkPerformanceGoal.order(:title).limit(200).to_a
  end

  def save_template_questions(template)
    raw = params[:questions]
    return if raw.blank?
    template.questions.destroy_all
    position = 0
    raw.each_value do |q|
      next if q[:prompt].blank? || q[:_destroy].to_s == '1'
      position += 1
      template.questions.create(:section_title => q[:section_title], :prompt => q[:prompt],
                                :kind => q[:kind].presence || 'text', :answered_by => q[:answered_by].presence || 'all',
                                :weight => q[:weight].presence || 1, :required => q[:required].to_s == '1',
                                :position => position)
    end
  end
end
