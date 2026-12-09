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
  before_action :check_admin_perm, :only => [:save, :destroy, :seed_template]

  def index
    @tasks = WkOnboardingTask.for_user(@user.id)
    @total = @tasks.size
    @completed = @tasks.count { |t| t.status == 'completed' }
    @progress = @total.zero? ? 0 : (@completed * 100 / @total)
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
    template = (Setting.plugin_redmine_wktime['wktime_onboarding_template'] rescue nil).to_s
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
