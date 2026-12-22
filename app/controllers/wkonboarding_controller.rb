# ERPmine - ERP for service industry
# Copyright (C) 2011-  Adhi software pvt ltd
#
# This program is free software; you can redistribute it and/or
# modify it under the terms of the GNU General Public License
# as published by the Free Software Foundation; either version 2
# of the License, or (at your option) any later version.

class WkonboardingController < WkbaseController
  menu_item :wkattendance
  include WktimeHelper

  before_action :require_login
  before_action :load_target_user
  before_action :check_admin_perm, :only => [:save, :destroy, :seed_template, :template_task_save, :template_task_add, :template_new, :template_edit, :templates, :checklist_new, :checklist_start, :checklist_cancel]

  def index
    @include_finished = params[:include_finished].to_s == '1'
    @tasks = WkOnboardingTask.for_user(@user.id)
    @tasks = @tasks.reject { |t| %w[completed skipped cancelled].include?(t.status) } unless @include_finished
    @total = @tasks.size
    @completed = @tasks.count { |t| t.status == 'completed' }
    @progress = @total.zero? ? 0 : (@completed * 100 / @total)
  end

  # Onboarding checklists: one row per employee with the progress of the tasks.
  def checklists
    @tasks = WkOnboardingTask.order(:user_id, :position).to_a
    @by_user = @tasks.group_by(&:user_id)
    @users = User.where(:id => @by_user.keys).index_by(&:id)
    @status = params[:status].presence || 'open'
    @type = params[:kind].presence || params[:type].presence
    @department_id = params[:department_id].presence
    @types = @tasks.map(&:category).compact.uniq.sort
    @departments = WkCrmEnumeration.where(:enum_type => 'DP').order(:name).to_a
    if @department_id.present?
      ids = WkUser.where(:department_id => @department_id).pluck(:user_id)
      @by_user = @by_user.select { |user_id, _tasks| ids.include?(user_id) }
    end
    if @type.present?
      @by_user = @by_user.select { |_user_id, tasks| tasks.any? { |t| t.category == @type } }
    end
    @by_user = @by_user.select do |_user_id, tasks|
      done = tasks.count { |t| t.status == 'completed' }
      overdue = tasks.count { |t| t.status != 'completed' && t.status != 'cancelled' && t.due_date.present? && t.due_date < Date.current }
      case @status
      when 'completed' then done == tasks.size
      when 'cancelled' then tasks.all? { |t| t.status == 'cancelled' }
      when 'overdue' then overdue > 0
      when 'all' then true
      else done != tasks.size && !tasks.all? { |t| t.status == 'cancelled' }
      end
    end
    @checklist_pages = Paginator.new @by_user.size, per_page_option, params['page']
    sliced = @by_user.to_a.slice(@checklist_pages.offset, @checklist_pages.per_page) || []
    @by_user = sliced.to_h
  end

  # One employee's checklist.
  def checklist
    @user = User.find_by(:id => params[:user_id])
    if @user.nil?
      render_403
      return
    end
    @tasks = WkOnboardingTask.where(:user_id => @user.id).order(:position, :id).to_a
  end

  # Cancels a checklist: every task still open is marked cancelled and kept for
  # the record.
  def checklist_cancel
    @user = User.find_by(:id => params[:user_id])
    if @user.nil?
      render_403
      return
    end
    open_tasks = WkOnboardingTask.where(:user_id => @user.id, :status => %w[pending in_progress])
    count = open_tasks.count
    open_tasks.find_each do |task|
      task.status = 'cancelled'
      task.skip_reason = l(:label_wk_checklist_cancelled)
      task.save
    end
    WkHrAuditLog.record!('onboarding.checklist_cancelled', @user, { :cancelled => count })
    flash[:notice] = l(:notice_wk_onboarding_cancelled, :count => count)
    redirect_to action: 'checklists'
  end

  def templates
    @templates = WkOnboardingTemplate.order(:name).to_a
  end

  def template_new
    @template = WkOnboardingTemplate.new(:active => true)
    load_template_options
    render :template_form
  end

  def template_edit
    @template = WkOnboardingTemplate.find_by(:id => params[:id])
    if @template.nil?
      render_404
      return
    end
    load_template_options
    @task_rows = @template.task_rows
    render :template_form
  end

  def load_template_options
    @departments = WkCrmEnumeration.where(:enum_type => 'DP').order(:name).to_a
    @locations = WkLocation.order(:name).to_a
    @roles = WkHrRole.order(:name).to_a
    @users = User.active.order(:firstname, :lastname).to_a
  end

  # Saves one task row of a checklist template.
  def template_task_save
    template = WkOnboardingTemplate.find_by(:id => params[:template_id])
    if template.nil?
      render_403
      return
    end
    rows = template.task_rows
    index = params[:row].to_i
    attrs = params[:item].presence || params[:task] || {}
    row = (rows[index] ||= WkOnboardingTemplate.blank_task_row)
    WkOnboardingTemplate::TASK_FIELDS.each do |key|
      row[key] = attrs[key].to_s.strip if attrs.key?(key)
    end
    template.tasks = rows.map { |r| WkOnboardingTemplate.serialise_task_row(r) }.join("\n")
    if template.save
      flash[:notice] = l(:notice_successful_update)
    else
      flash[:error] = template.errors.full_messages.join('<br>')
    end
    redirect_to action: 'template_edit', id: template.id
  end

  def template_task_add
    template = WkOnboardingTemplate.find_by(:id => params[:template_id])
    if template.nil?
      render_403
      return
    end
    rows = template.task_rows
    rows << WkOnboardingTemplate.blank_task_row
    template.tasks = rows.map { |r| WkOnboardingTemplate.serialise_task_row(r) }.join("\n")
    template.save
    redirect_to action: 'template_edit', id: template.id
  end

  def checklist_new
    @templates = WkOnboardingTemplate.active.order(:name).to_a
    @users = User.active.order(:firstname, :lastname).to_a
  end

  # Starts a checklist for an employee from a template.
  def checklist_start
    template = WkOnboardingTemplate.active.find_by(:id => params[:template_id])
    employee = User.find_by(:id => params[:employee_id])
    if template.nil? || employee.nil?
      flash[:error] = l(:error_wk_onboarding_no_template)
      redirect_to action: 'checklist_new'
      return
    end
    anchor_date = params[:anchor_date].presence || params[:reference_date].presence || Date.current
    created = WkOnboardingTemplate.create_tasks_for(template, employee, anchor_date, User.current.id)
    flash[:notice] = l(:notice_wk_onboarding_seeded, :count => created)
    redirect_to action: 'checklist', user_id: employee.id
  end

  # One onboarding task: mark it done or skipped and store the comment.
  def task_update
    task = WkOnboardingTask.find_by(:id => params[:task_id], :user_id => @user.id)
    if task.nil?
      render_403
      return
    end
    unless validateERPPermission('A_EMP') || @user.id == User.current.id
      render_403
      return
    end
    action_name = params[:commit_action].to_s
    task.comment = params[:comment]
    case action_name
    when 'done'
      task.status = 'completed'
      task.skip_reason = nil
    when 'skip'
      task.status = 'skipped'
      task.skip_reason = params[:skip_reason]
    end
    if task.save
      flash[:notice] = l(:notice_successful_update)
    else
      flash[:error] = task.errors.full_messages.join('<br>')
    end
    redirect_to action: 'checklist', user_id: @user.id
  end

  def save_template
    template = params[:template_id].present? ? WkOnboardingTemplate.find_by(:id => params[:template_id]) : WkOnboardingTemplate.new
    if template.nil?
      render_403
      return
    end
    attrs = params[:template] || {}
    template.name = attrs[:name]
    template.description = attrs[:description]
    template.tasks = attrs[:tasks] if attrs.key?(:tasks)
    template.kind = attrs[:kind] if WkOnboardingTemplate::KINDS.include?(attrs[:kind].to_s)
    template.departments = Array(attrs[:departments]).reject(&:blank?).join(',')
    template.locations = Array(attrs[:locations]).reject(&:blank?).join(',')
    template.employment_type = attrs[:employment_type].presence
    template.active = attrs[:active].to_s == '1'
    if template.save
      flash[:notice] = l(:notice_successful_update)
      redirect_to action: 'template_edit', id: template.id
    else
      flash[:error] = template.errors.full_messages.join('<br>')
      redirect_to action: 'templates'
    end
  end

  def destroy_template
    WkOnboardingTemplate.find_by(:id => params[:id])&.destroy
    flash[:notice] = l(:notice_successful_delete)
    redirect_to action: 'templates'
  end

  def save
    task = params[:task_id].present? ? WkOnboardingTask.find_by(:id => params[:task_id], :user_id => @user.id) : WkOnboardingTask.new
    if task.nil?
      render_403
      return
    end

    task.user_id = @user.id
    task.name = params[:task_name]
    task.category = params[:task_category]
    task.due_date = params[:task_due_date].presence
    task.owner = params[:task_owner].to_s.strip.presence if params.key?(:task_owner)
    task.notes = params[:task_notes]
    task.position = params[:task_position].presence
    task.status = params[:task_status] if WkOnboardingTask::STATUSES.include?(params[:task_status])
    task.status = 'pending' if task.status.blank?
    task.created_by_user_id = User.current.id if task.new_record?

    if task.save
      flash[:notice] = l(:notice_successful_update)
    else
      flash[:error] = task.errors.full_messages.join("<br>")
    end
    redirect_to action: 'index', user_id: @user.id
  end

  def toggle
    task = WkOnboardingTask.find_by(:id => params[:task_id], :user_id => @user.id)
    if task.nil?
      render_403
      return
    end
    unless validateERPPermission('A_EMP') || @user.id == User.current.id
      render_403
      return
    end

    task.status = task.status == 'completed' ? 'pending' : 'completed'
    task.save
    redirect_to action: 'index', user_id: @user.id
  end

  def destroy
    task = WkOnboardingTask.find_by(:id => params[:task_id], :user_id => @user.id)
    if task
      task.destroy
      flash[:notice] = l(:notice_successful_delete)
    else
      flash[:error] = l(:notice_not_authorized)
    end
    redirect_to action: 'index', user_id: @user.id
  end

  # Creates the checklist for this employee from the configurable template
  # stored in the plugin settings (one task per line, optional "Name|Category").
  def seed_template
    template = WkOnboardingTemplate.active.order(:id).first&.tasks.to_s
    if template.strip.empty?
      template = (Setting.plugin_redmine_wktime['wktime_onboarding_template'] rescue nil).to_s
    end
    if template.strip.empty?
      flash[:error] = l(:error_wk_onboarding_no_template)
      redirect_to action: 'index', user_id: @user.id
      return
    end

    created = 0
    position = WkOnboardingTask.where(:user_id => @user.id).maximum(:position).to_i
    template.split("\n").each do |line|
      line = line.strip
      next if line.empty?
      name, category = line.split('|')
      name = name.to_s.strip
      next if name.empty?
      position += 1
      task = WkOnboardingTask.new(:user_id => @user.id, :name => name, :category => category.to_s.strip.presence,
                                  :status => 'pending', :position => position, :created_by_user_id => User.current.id)
      created += 1 if task.save
    end
    flash[:notice] = l(:notice_wk_onboarding_seeded, :count => created)
    redirect_to action: 'index', user_id: @user.id
  end

  private

  def load_target_user
    if params[:user_id].present?
      unless validateERPPermission('A_EMP')
        render_403
        return
      end
      @user = User.find_by(:id => params[:user_id])
    else
      @user = User.current
    end
    render_403 if @user.nil?
  end

  def check_admin_perm
    render_403 unless validateERPPermission('A_EMP')
  end
end
