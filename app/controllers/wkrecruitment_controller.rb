class WkrecruitmentController < WkbaseController
  menu_item :wkattendance
  include WktimeHelper

  before_action :require_login
  before_action :check_recruitment_perm
  skip_before_action :check_recruitment_perm, :only => [:jobs, :job_apply]
  before_action :check_recruitment_admin_perm, :only => [:requisition_save, :requisition_destroy, :requisition_close,
                                                         :stage_save, :stage_destroy, :approval_decide,
                                                         :interview_save, :interview_destroy, :candidate_anonymize,
                                                         :application_offer_event]

  # Recruitment landing page: the requisitions list, as on the scrap's page.
  def index
    load_requisition_list
    render :requisitions
  end

  def requisitions
    load_requisition_list
  end

  def load_requisition_list
    @requisitions = WkRecruitmentRequisition.includes(:department, :hiring_manager, :location).recent.limit(200).to_a
    @departments = WkCrmEnumeration.where(:enum_type => 'DP').order(:name).to_a
    @department_options = requisition_department_options
    @status = params[:status].presence || 'live'
    @department_id = params[:department_id].presence
    @q = params[:q].to_s.strip
    case @status
    when 'all' then nil
    when 'live' then @requisitions = @requisitions.reject { |r| %w[closed cancelled].include?(r.status) }
    when 'final' then @requisitions = @requisitions.select { |r| %w[closed cancelled].include?(r.status) }
    else @requisitions = @requisitions.select { |r| r.status == @status }
    end
    @requisitions = @requisitions.select { |r| r.department_id == @department_id.to_i } if @department_id.present?
    if @q.present?
      needle = @q.downcase
      @requisitions = @requisitions.select { |r| r.title.to_s.downcase.include?(needle) || r.reference.to_s.downcase.include?(needle) }
    end
  end

  # Department select options: parents before their children, depth as em dashes.
  def requisition_department_options
    rows = WkCrmEnumeration.where(:enum_type => 'DP').order(:name).pluck(:id, :name, :department_id)
    children = rows.group_by { |_id, _name, parent| parent }
    options = []
    walk = lambda do |parent_id, depth|
      (children[parent_id] || []).each do |id, name, _parent|
        label = depth.zero? ? name : "#{('— ' * depth).strip} #{name}"
        options << [label, id]
        walk.call(id, depth + 1)
      end
    end
    walk.call(nil, 0)
    orphans = rows.map(&:first) - options.map(&:last)
    orphans.each { |id| row = rows.find { |r| r.first == id }; options << [row[1], id] }
    options
  end

  def requisition_edit
    @requisition = params[:id].present? ? WkRecruitmentRequisition.find_by(:id => params[:id]) : WkRecruitmentRequisition.new
    if @requisition.nil?
      render_403
      return
    end
    load_requisition_options
  end

  def requisition_save
    requisition = params[:id].present? ? WkRecruitmentRequisition.find_by(:id => params[:id]) : WkRecruitmentRequisition.new
    if requisition.nil?
      render_403
      return
    end
    attrs = params[:requisition] || {}
    requisition.title = attrs[:title]
    requisition.reference = attrs[:reference]
    requisition.department_id = attrs[:department_id].presence
    requisition.position_id = attrs[:position_id].presence
    requisition.location_id = attrs[:location_id].presence
    requisition.employment_type = attrs[:employment_type].presence
    requisition.headcount = attrs[:headcount].presence || 1
    requisition.target_start = attrs[:target_on].presence || attrs[:target_start].presence
    requisition.hiring_manager_id = attrs[:hiring_manager_id].presence
    requisition.recruiter_ids = Array(attrs[:recruiter_ids]).reject(&:blank?).join(',')
    requisition.description = attrs[:description]
    requisition.allow_internal_applications = attrs[:allow_internal_applications].to_s == '1'
    requisition.allow_referrals = attrs[:allow_referrals].to_s == '1'
    requisition.internal_posting = attrs[:internal_posting].to_s == '1' if attrs.key?(:internal_posting)
    requisition.posting_everyone = attrs[:posting_everyone].to_s == '1' if attrs.key?(:posting_everyone)
    requisition.posting_group_ids = Array(attrs[:posting_group_ids]).reject(&:blank?).join(',') if attrs.key?(:posting_group_ids)
    requisition.posting_user_ids = Array(attrs[:posting_user_ids]).reject(&:blank?).join(',') if attrs.key?(:posting_user_ids)
    requisition.posting_project_ids = Array(attrs[:posting_project_ids]).reject(&:blank?).join(',') if attrs.key?(:posting_project_ids)
    requisition.posting_department_ids = Array(attrs[:posting_department_ids]).reject(&:blank?).join(',') if attrs.key?(:posting_department_ids)
    requisition.approval_rule = attrs[:approval_rule].to_s == 'all' ? 'all' : 'any'
    requisition.status = attrs[:status].presence || 'draft'

    if requisition.save
      flash[:notice] = l(:notice_successful_update)
      redirect_to action: 'requisitions'
    else
      flash[:error] = requisition.errors.full_messages.join('<br>')
      @requisition = requisition
      load_requisition_options
      render :requisition_edit
    end
  end

  def requisition_destroy
    WkRecruitmentRequisition.find_by(:id => params[:id])&.destroy
    flash[:notice] = l(:notice_successful_delete)
    redirect_to action: 'requisitions'
  end

  def requisition
    @requisition = WkRecruitmentRequisition.find_by(:id => params[:id])
    if @requisition.nil?
      render_403
      return
    end
    @applications = @requisition.applications.includes(:candidate, :stage).to_a
    @candidates = WkRecruitmentCandidate.order(:first_name, :last_name).limit(500).to_a
    @stages = WkRecruitmentStage.active.ordered.to_a
    @approvals = @requisition.approvals.includes(:approver).to_a
    @filled = @applications.count { |a| a.status == 'hired' }
    @recruiters = User.where(:id => @requisition.recruiter_id_list).order(:id).to_a
  end

  # Internal job board: open requisitions that accept internal applications.
  def board
    @requisitions = WkRecruitmentRequisition.where(:status => 'open', :allow_internal_applications => true)
                                            .includes(:department, :location, :hiring_manager).recent.to_a
    applied_ids = WkRecruitmentApplication.joins(:candidate)
                                          .where(:wk_recruitment_candidates => { :source => 'internal' })
                                          .pluck(:requisition_id)
    @applied = applied_ids
  end

  def board_apply
    requisition = WkRecruitmentRequisition.find_by(:id => params[:id])
    if requisition.nil? || requisition.status != 'open' || !requisition.allow_internal_applications
      flash[:error] = l(:error_wk_rec_internal_closed)
      redirect_to action: 'board'
      return
    end
    candidate = WkRecruitmentCandidate.find_or_initialize_by(:email => User.current.mail, :source => 'internal')
    candidate.first_name = User.current.firstname
    candidate.last_name = User.current.lastname
    candidate.consent_on = Date.current
    candidate.save
    application = WkRecruitmentApplication.find_or_initialize_by(:requisition_id => requisition.id,
                                                                 :candidate_id => candidate.id)
    if application.new_record?
      application.status = 'active'
      application.applied_on = Date.current
      application.stage_id = WkRecruitmentStage.ordered.first&.id
      application.save
      flash[:notice] = l(:notice_successful_update)
    else
      flash[:error] = l(:error_wk_recruitment_application_exists)
    end
    redirect_to action: 'board'
  end

  # Internal jobs: open requisitions shared on the internal job board, and for
  # recruiters the open ones that are not on the board yet.
  def jobs
    @open_jobs = WkRecruitmentRequisition.where(:status => 'open', :allow_internal_applications => true)
                                         .includes(:department, :location).order(:title).to_a
    @unposted = if validateERPPermission('A_EMP')
                  WkRecruitmentRequisition.where(:status => 'open', :allow_internal_applications => false)
                                          .order(:title).to_a
                else
                  []
                end
  end

  def job_post
    unless validateERPPermission('A_EMP')
      render_403
      return
    end
    requisition = WkRecruitmentRequisition.find_by(:id => params[:id])
    if requisition.nil?
      render_403
      return
    end
    requisition.update(:allow_internal_applications => true)
    WkHrAuditLog.record!('recruitment.job_posted', nil, { :requisition => requisition.title })
    flash[:notice] = l(:notice_successful_update)
    redirect_to action: 'jobs'
  end

  def job_apply
    requisition = WkRecruitmentRequisition.find_by(:id => params[:id])
    if requisition.nil? || requisition.status != 'open' || !requisition.allow_internal_applications
      render_403
      return
    end
    candidate = WkRecruitmentCandidate.find_by(:email => User.current.mail)
    if candidate.nil?
      parts = User.current.name.to_s.split(' ')
      candidate = WkRecruitmentCandidate.create(:first_name => parts.shift.to_s.presence || User.current.login,
                                                :last_name => parts.join(' ').presence || '-',
                                                :email => User.current.mail, :source => 'internal')
    end
    application = WkRecruitmentApplication.find_or_initialize_by(:requisition_id => requisition.id,
                                                                 :candidate_id => candidate.id)
    if application.new_record?
      application.status = 'active'
      application.applied_on = Date.current
      application.save
      flash[:notice] = l(:notice_successful_create)
    else
      flash[:notice] = l(:label_wk_already_applied)
    end
    redirect_to action: 'jobs'
  end

  # One candidate with the applications they sent.
  def candidate_show
    @candidate = WkRecruitmentCandidate.find_by(:id => params[:id])
    if @candidate.nil?
      render_404
      return
    end
    @applications = WkRecruitmentApplication.where(:candidate_id => @candidate.id).includes(:requisition, :stage).to_a
  end

  # One application: stage move, rejection, interviews and offers.
  def application_show
    @application = WkRecruitmentApplication.includes(:candidate, :requisition, :stage).find_by(:id => params[:id])
    if @application.nil?
      render_404
      return
    end
    @stages = WkRecruitmentStage.ordered.to_a
    @interviews = WkRecruitmentInterview.where(:application_id => @application.id).ordered.to_a
    @offers = WkRecruitmentOffer.where(:application_id => @application.id).recent.to_a
    @positions = WkCrmEnumeration.where(:enum_type => 'PS', :active => true).order(:position, :name).to_a
    @interviewers = User.active.order(:firstname, :lastname).limit(300).to_a
  end

  def application_move
    application = WkRecruitmentApplication.find_by(:id => params[:id])
    if application.nil?
      render_403
      return
    end
    application.stage_id = params[:stage_id].presence || application.stage_id
    application.note = params[:note].to_s.strip.presence if params.key?(:note)
    if application.save
      flash[:notice] = l(:notice_successful_update)
    else
      flash[:error] = application.errors.full_messages.join('<br>')
    end
    redirect_to action: 'application_show', id: application.id
  end

  def application_reject
    application = WkRecruitmentApplication.find_by(:id => params[:id])
    if application.nil?
      render_403
      return
    end
    application.status = 'rejected'
    application.rejection_reason = params[:rejection_reason].presence || 'other'
    application.rejection_note = params[:note].to_s.strip.presence
    if application.save
      flash[:notice] = l(:notice_successful_update)
    else
      flash[:error] = application.errors.full_messages.join('<br>')
    end
    redirect_to action: 'application_show', id: application.id
  end

  def application_withdraw
    application = WkRecruitmentApplication.find_by(:id => params[:id])
    if application.nil?
      render_403
      return
    end
    application.status = 'withdrawn'
    if application.save
      flash[:notice] = l(:notice_successful_update)
    else
      flash[:error] = application.errors.full_messages.join('<br>')
    end
    redirect_to action: 'application_show', id: application.id
  end

  def application_interview_save
    application = WkRecruitmentApplication.find_by(:id => params[:id])
    if application.nil?
      render_403
      return
    end
    attrs = params[:interview] || {}
    interview = WkRecruitmentInterview.new(:application_id => application.id)
    interview.scheduled_at = parse_interview_time(attrs[:starts_at], attrs[:scheduled_date], attrs[:scheduled_time])
    interview.duration_minutes = attrs[:duration_minutes].presence || 60
    interview.interview_kind = attrs[:interview_kind].presence || 'video'
    interview.meeting_place = attrs[:meeting_place].to_s.strip.presence
    interview.location = interview.meeting_place
    interview.interviewer_ids = Array(attrs[:interviewer_ids]).reject(&:blank?).join(',')
    interview.interviewer = User.where(:id => Array(attrs[:interviewer_ids]).reject(&:blank?))
                               .order(:id).map { |u| u.name.to_s }.join(', ').presence
    interview.status = 'scheduled'
    if interview.scheduled_at.nil?
      flash[:error] = l(:error_wk_interview_schedule_required)
    elsif interview.save
      flash[:notice] = l(:notice_successful_update)
    else
      flash[:error] = interview.errors.full_messages.join('<br>')
    end
    redirect_to action: 'application_show', id: application.id
  end

  def application_offer_save
    application = WkRecruitmentApplication.find_by(:id => params[:id])
    if application.nil?
      render_403
      return
    end
    attrs = params[:offer] || {}
    offer = WkRecruitmentOffer.new(:application_id => application.id, :status => 'draft')
    offer.proposed_start_on = attrs[:proposed_start_on].presence
    offer.position_id = attrs[:position_id].presence
    offer.notes = attrs[:notes]
    if offer.save
      flash[:notice] = l(:notice_successful_update)
    else
      flash[:error] = offer.errors.full_messages.join('<br>')
    end
    redirect_to action: 'application_show', id: application.id
  end

  # One step of the offer workflow (send / accept / decline / withdraw).
  def application_offer_event
    offer = WkRecruitmentOffer.find_by(:id => params[:id])
    if offer.nil?
      render_403
      return
    end
    event = params[:event].to_s
    unless WkRecruitmentOffer.events_for(offer.status).include?(event)
      flash[:error] = l(:error_wk_rec_offer_event, :status => offer.status)
      redirect_to action: 'application_show', id: offer.application_id
      return
    end
    if offer.apply_event(event)
      WkHrAuditLog.record!('recruitment.offer_' + event, offer.application, { :offer_id => offer.id, :status => offer.status })
      flash[:notice] = l(:notice_successful_update)
    else
      flash[:error] = offer.errors.full_messages.join('<br>')
    end
    redirect_to action: 'application_show', id: offer.application_id
  end

  def requisition_close
    requisition = WkRecruitmentRequisition.find_by(:id => params[:id])
    if requisition.nil?
      render_403
      return
    end
    requisition.status = 'closed'
    requisition.closing_reason = params[:reason].to_s.strip.presence if requisition.respond_to?(:closing_reason=)
    if requisition.save
      flash[:notice] = l(:notice_successful_update)
    else
      flash[:error] = requisition.errors.full_messages.join('<br>')
    end
    redirect_to action: 'requisition', id: requisition.id
  end

  def candidates
    @candidates = WkRecruitmentCandidate.recent.limit(200).to_a
    @application_counts = WkRecruitmentApplication.group(:candidate_id).count
    @source = params[:source].presence
    @q = params[:q].to_s.strip
    @candidates = @candidates.select { |c| c.source == @source } if @source.present?
    if @q.present?
      needle = @q.downcase
      @candidates = @candidates.select { |c| c.name.to_s.downcase.include?(needle) || c.email.to_s.downcase.include?(needle) }
    end
  end

  def candidate_edit
    @candidate = params[:id].present? ? WkRecruitmentCandidate.find_by(:id => params[:id]) : WkRecruitmentCandidate.new
    if @candidate.nil?
      render_403
      return
    end
  end

  def candidate_save
    candidate = params[:id].present? ? WkRecruitmentCandidate.find_by(:id => params[:id]) : WkRecruitmentCandidate.new
    if candidate.nil?
      render_403
      return
    end
    attrs = params[:candidate] || {}
    candidate.first_name = attrs[:first_name]
    candidate.last_name = attrs[:last_name]
    candidate.email = attrs[:email]
    candidate.phone = attrs[:phone]
    candidate.source = attrs[:source].presence
    candidate.consent_on = attrs[:consent_on].presence
    candidate.notes = attrs[:notes]
    if candidate.save
      store_cv(candidate) if params[:candidate].present? && params[:candidate][:cv].present?
      flash[:notice] = l(:notice_successful_update)
      redirect_to action: 'candidates'
    else
      flash[:error] = candidate.errors.full_messages.join('<br>')
      @candidate = candidate
      render :candidate_edit
    end
  end

  def candidate_destroy
    WkRecruitmentCandidate.find_by(:id => params[:id])&.destroy
    flash[:notice] = l(:notice_successful_delete)
    redirect_to action: 'candidates'
  end

  # Anonymize removes the candidate's personal data but keeps the pipeline rows.
  def candidate_anonymize
    candidate = WkRecruitmentCandidate.find_by(:id => params[:id])
    if candidate.nil?
      render_403
      return
    end
    candidate.first_name = l(:label_wk_rec_anonymized)
    candidate.last_name = candidate.id.to_s
    candidate.email = nil
    candidate.phone = nil
    candidate.notes = nil
    candidate.consent_on = nil
    candidate.cv_attachment_id = nil
    if candidate.save
      WkHrAuditLog.record!('recruitment.candidate_anonymized', candidate)
      flash[:notice] = l(:notice_successful_update)
    else
      flash[:error] = candidate.errors.full_messages.join('<br>')
    end
    redirect_to action: 'candidate_show', id: candidate.id
  end

  def application_add
    requisition = WkRecruitmentRequisition.find_by(:id => params[:requisition_id])
    candidate = WkRecruitmentCandidate.find_by(:id => params[:candidate_id])
    if requisition.nil? || candidate.nil?
      flash[:error] = l(:notice_not_authorized)
      redirect_to action: 'requisitions'
      return
    end
    blocked = blocked_application_reason(requisition, candidate)
    if blocked.present?
      flash[:error] = blocked
      redirect_to action: 'requisition', id: requisition.id
      return
    end
    application = WkRecruitmentApplication.find_or_initialize_by(:requisition_id => requisition.id, :candidate_id => candidate.id)
    if application.new_record?
      application.stage_id = params[:stage_id].presence
      application.status = 'active'
      application.applied_on = Date.current
      application.save
      flash[:notice] = l(:notice_successful_update)
    else
      flash[:error] = l(:error_wk_recruitment_application_exists)
    end
    redirect_to action: 'requisition', id: requisition.id
  end

  # The requisition decides whether internal and referral candidates may apply.
  def blocked_application_reason(requisition, candidate)
    source = candidate.source.to_s.strip.downcase
    return l(:error_wk_rec_internal_closed) if source == 'internal' && !requisition.allow_internal_applications
    return l(:error_wk_rec_referrals_closed) if source == 'referral' && !requisition.allow_referrals
    nil
  end

  def application_update
    application = WkRecruitmentApplication.find_by(:id => params[:id])
    if application.nil?
      render_403
      return
    end
    application.stage_id = params[:stage_id].presence
    application.status = params[:status].presence if WkRecruitmentApplication::STATUSES.include?(params[:status].to_s)
    application.rejection_reason = params[:rejection_reason]
    if application.save
      flash[:notice] = l(:notice_successful_update)
    else
      flash[:error] = application.errors.full_messages.join('<br>')
    end
    redirect_to action: 'requisition', id: application.requisition_id
  end

  def stages
    @stages = WkRecruitmentStage.ordered.to_a
  end

  def stage_save
    stage = params[:id].present? ? WkRecruitmentStage.find_by(:id => params[:id]) : WkRecruitmentStage.new
    if stage.nil?
      render_403
      return
    end
    stage.name = params[:stage][:name]
    stage.code = params[:stage][:code]
    stage.stage_kind = params[:stage][:stage_kind].presence || 'screening'
    stage.color = params[:stage][:color]
    stage.sort_order = params[:stage][:sort_order].presence || 0
    stage.status = params[:stage][:status].presence || 'active'
    if stage.save
      flash[:notice] = l(:notice_successful_update)
    else
      flash[:error] = stage.errors.full_messages.join('<br>')
    end
    redirect_to action: 'stages'
  end

  def stage_destroy
    stage = WkRecruitmentStage.find_by(:id => params[:id])
    if stage.nil?
      flash[:error] = l(:notice_not_authorized)
    elsif WkRecruitmentApplication.where(:stage_id => stage.id).exists?
      flash[:error] = l(:error_wk_recruitment_stage_in_use)
    else
      stage.destroy
      flash[:notice] = l(:notice_successful_delete)
    end
    redirect_to action: 'stages'
  end

  # Interview schedule: one row per interview booked against an application.
  def interviews
    @interviews = WkRecruitmentInterview.includes(:application => [:candidate, :requisition]).ordered.limit(300).to_a
    @interview = params[:id].present? ? WkRecruitmentInterview.find_by(:id => params[:id]) : WkRecruitmentInterview.new
    @applications = WkRecruitmentApplication.includes(:candidate, :requisition).order(:id => :desc).limit(300).to_a
  end

  def interview_save
    attrs = params[:interview] || {}
    interview = params[:id].present? ? WkRecruitmentInterview.find_by(:id => params[:id]) : WkRecruitmentInterview.new
    if interview.nil?
      render_403
      return
    end
    interview.application_id = attrs[:application_id]
    interview.scheduled_at = parse_interview_time(attrs[:scheduled_at], attrs[:scheduled_date], attrs[:scheduled_time])
    interview.duration_minutes = attrs[:duration_minutes].presence || 60
    interview.mode = attrs[:mode].presence
    interview.location = attrs[:location].to_s.strip.presence
    interview.interviewer = attrs[:interviewer].to_s.strip.presence
    interview.status = attrs[:status].presence || 'scheduled'
    interview.notes = attrs[:notes].to_s.strip.presence
    if interview.scheduled_at.nil?
      flash[:error] = l(:error_wk_interview_schedule_required)
    elsif interview.save
      flash[:notice] = l(:notice_successful_update)
    else
      flash[:error] = interview.errors.full_messages.join('<br>')
    end
    redirect_to action: 'interviews'
  end

  def interview_destroy
    interview = WkRecruitmentInterview.find_by(:id => params[:id])
    if interview.nil?
      flash[:error] = l(:notice_not_authorized)
    else
      interview.destroy
      flash[:notice] = l(:notice_successful_delete)
    end
    redirect_to action: 'interviews'
  end

  def approvals
    @approvals = WkRecruitmentApproval.includes(:requisition, :approver).order(:id => :desc).limit(200).to_a
  end

  def approval_decide
    approval = WkRecruitmentApproval.find_by(:id => params[:id])
    if approval.nil?
      render_403
      return
    end
    decision = params[:decision].to_s
    unless %w[approved rejected].include?(decision)
      flash[:error] = l(:notice_not_authorized)
      redirect_to action: 'approvals'
      return
    end
    approval.update(:status => decision, :decided_at => Time.current, :comment => params[:comment])
    apply_approval_rule(approval.requisition)
    flash[:notice] = l(:notice_successful_update)
    redirect_to action: 'approvals'
  end

  # Download of the CV stored on the candidate.
  def candidate_cv
    candidate = WkRecruitmentCandidate.find_by(:id => params[:id])
    attachment = candidate.present? && candidate.cv_attachment_id.present? ? Attachment.find_by(:id => candidate.cv_attachment_id) : nil
    if attachment.nil?
      flash[:error] = l(:error_wk_document_no_file)
      redirect_to action: 'candidates'
      return
    end
    send_file(attachment.diskfile, :filename => attachment.filename, :type => attachment.content_type)
  end

  private

  # Stores the uploaded CV as an attachment on the candidate.
  def store_cv(candidate)
    uploaded = params[:candidate][:cv]
    return nil unless uploaded.respond_to?(:original_filename)
    attachment = Attachment.new(:file => uploaded, :author => User.current, :filename => uploaded.original_filename)
    attachment.container_type = 'WkRecruitmentCandidate'
    attachment.container_id = candidate.id
    return nil unless attachment.save
    candidate.update_columns(:cv_attachment_id => attachment.id)
    attachment
  end

  # 'any' opens the requisition as soon as one approver agrees; 'all' needs every
  # approval row. A rejection always sends the requisition back to draft.
  def apply_approval_rule(requisition)
    statuses = requisition.approvals.pluck(:status)
    if statuses.include?('rejected')
      requisition.update(:status => 'draft')
    elsif requisition.approval_rule == 'all'
      requisition.update(:status => 'open') if statuses.any? && statuses.all? { |s| s == 'approved' }
    elsif statuses.include?('approved')
      requisition.update(:status => 'open')
    end
  end

  # The schedule field is a datetime-local value; the date and time fields are
  # the fallback for browsers that post them separately.
  def parse_interview_time(value, date, time)
    text = value.to_s.strip
    if text.present?
      begin
        return Time.zone.parse(text)
      rescue ArgumentError
        return nil
      end
    end
    return nil if date.blank? || time.blank?
    begin
      Time.zone.parse("#{date.to_s.strip} #{time.to_s.strip}")
    rescue ArgumentError
      nil
    end
  end

  def check_recruitment_perm
    render_403 unless validateERPPermission('A_EMP') || validateERPPermission('A_ATTEND')
  end

  def check_recruitment_admin_perm
    render_403 unless validateERPPermission('A_EMP')
  end

  def load_requisition_options
    @departments = WkCrmEnumeration.where(:enum_type => 'DP').order(:name).to_a
    @positions = WkCrmEnumeration.where(:enum_type => 'PS').order(:position, :name).to_a
    @locations = WkLocation.order(:name).to_a
    @users = User.active.order(:firstname, :lastname).to_a
    @groups = WkHolidayGroup.order(:name).to_a
    @projects = Project.active.order(:name).to_a
  end
end
