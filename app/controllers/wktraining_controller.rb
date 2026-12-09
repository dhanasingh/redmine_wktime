# ERPmine - ERP for service industry
# Copyright (C) 2011-  Adhi software pvt ltd
#
# This program is free software; you can redistribute it and/or
# modify it under the terms of the GNU General Public License
# as published by the Free Software Foundation; either version 2
# of the License, or (at your option) any later version.

class WktrainingController < WkbaseController
  menu_item :wkattendance
  include WktimeHelper

  before_action :require_login
  before_action :check_admin_perm, :only => [:save_course, :destroy_course, :assign, :destroy_assignment]

  def index
    @training_tab = params[:t_tab].presence || 'my'
    @is_hr_admin = validateERPPermission('A_EMP')
    @training_tab = 'my' if !@is_hr_admin && %w[team admin].include?(@training_tab)

    @my_assignments    = WkTrainingAssignment.for_user(User.current.id).includes(:training).order(:due_date)
    @courses           = WkTraining.active_courses
    @mandatory_courses = WkTraining.mandatory

    if @is_hr_admin
      @team_user_ids    = User.where(:parent_id => User.current.id).pluck(:id)
      @team_assignments = WkTrainingAssignment.where(:user_id => @team_user_ids).includes(:training, :user).order(:due_date)
      @all_courses      = WkTraining.order(:name)
      @all_users        = User.active.order(:firstname, :lastname).to_a
      @completion_by_course = WkTrainingAssignment.completed.group(:training_id).count
      @assigned_by_course   = WkTrainingAssignment.group(:training_id).count
    else
      @team_user_ids = []
      @team_assignments = []
      @all_courses = []
      @all_users = []
      @completion_by_course = {}
      @assigned_by_course = {}
    end
    render :index
  end

  def save_course
    course = params[:training_id].present? ? WkTraining.find_by(:id => params[:training_id]) : WkTraining.new
    if course.nil?
      flash[:error] = l(:notice_not_authorized)
      redirect_to action: 'index', t_tab: 'admin'
      return
    end

    course.name = params[:course_name]
    course.description = params[:course_description]
    course.category = params[:course_category]
    course.is_mandatory = params[:course_mandatory].to_s == '1'
    course.duration_hours = params[:course_duration]
    course.active = params[:course_active].to_s == '1'
    course.created_by_user_id = User.current.id if course.new_record?

    if course.save
      flash[:notice] = l(:notice_successful_update)
    else
      flash[:error] = course.errors.full_messages.join("<br>")
    end
    redirect_to action: 'index', t_tab: 'admin'
  end

  def destroy_course
    course = WkTraining.find_by(:id => params[:id])
    if course.nil?
      flash[:error] = l(:notice_not_authorized)
    elsif course.assignments.exists?
      flash[:error] = l(:error_wk_training_in_use)
    else
      course.destroy
      flash[:notice] = l(:notice_successful_delete)
    end
    redirect_to action: 'index', t_tab: 'admin'
  end

  def assign
    course = WkTraining.find_by(:id => params[:training_id])
    user_ids = Array(params[:user_ids]).reject(&:blank?).map(&:to_i).uniq
    if course.nil? || user_ids.empty?
      flash[:error] = l(:error_wk_training_assign_invalid)
      redirect_to action: 'index', t_tab: 'admin'
      return
    end

    created = 0
    skipped = 0
    user_ids.each do |uid|
      next unless User.exists?(:id => uid)
      assignment = WkTrainingAssignment.find_or_initialize_by(:training_id => course.id, :user_id => uid)
      if assignment.new_record?
        assignment.status = 'assigned'
        assignment.assigned_on = Date.current
        assignment.due_date = params[:due_date].presence
        assignment.assigned_by_user_id = User.current.id
        created += 1 if assignment.save
      else
        skipped += 1
      end
    end
    flash[:notice] = l(:notice_wk_training_assigned, :created => created, :skipped => skipped)
    redirect_to action: 'index', t_tab: 'admin'
  end

  def update_assignment
    assignment = WkTrainingAssignment.find_by(:id => params[:assignment_id])
    if assignment.nil?
      render_403
      return
    end
    unless validateERPPermission('A_EMP') || assignment.user_id == User.current.id
      render_403
      return
    end

    status = params[:assignment_status].to_s
    unless WkTrainingAssignment::STATUSES.include?(status)
      flash[:error] = l(:error_wk_training_invalid_status)
      redirect_to action: 'index', t_tab: params[:t_tab].presence || 'my'
      return
    end

    assignment.status = status
    assignment.due_date = params[:assignment_due_date].presence
    assignment.expiry_date = params[:assignment_expiry_date].presence
    assignment.score = params[:assignment_score].presence
    assignment.remarks = params[:assignment_remarks]

    if assignment.save
      flash[:notice] = l(:notice_successful_update)
    else
      flash[:error] = assignment.errors.full_messages.join("<br>")
    end
    redirect_to action: 'index', t_tab: params[:t_tab].presence || 'my'
  end

  def destroy_assignment
    assignment = WkTrainingAssignment.find_by(:id => params[:id])
    if assignment
      assignment.destroy
      flash[:notice] = l(:notice_successful_delete)
    else
      flash[:error] = l(:notice_not_authorized)
    end
    redirect_to action: 'index', t_tab: 'admin'
  end

  private

  def check_admin_perm
    render_403 unless validateERPPermission('A_EMP')
  end
end
