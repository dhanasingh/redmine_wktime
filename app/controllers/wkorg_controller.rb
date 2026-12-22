# Organisation master data: departments, job grades, positions, cost centres and
# legal entities, stored as WkCrmEnumeration rows (types DP, JG, PS, CC, LE).
class WkorgController < WkbaseController
  include WktimeHelper

  TYPES = { 'DP' => 'departments', 'JG' => 'job_grades', 'PS' => 'positions', 'CC' => 'cost_centers',
            'LE' => 'legal_entities', 'SK' => 'skills' }.freeze
  TITLES = { 'DP' => :label_wk_departments, 'JG' => :label_wk_job_grades, 'PS' => :label_wk_positions,
             'CC' => :label_wk_cost_centers, 'LE' => :label_wk_legal_entities, 'SK' => :label_wk_skills }.freeze

  before_action :require_login
  before_action :check_org_perm

  def index
    @enum_type = params[:type].to_s
    @org_tab = tab_for(@enum_type)
    @title = l(TITLES[@enum_type]) if TITLES[@enum_type]
    @entries = WkCrmEnumeration.where(:enum_type => @enum_type).order(:position, :name).to_a
    lookup_ids = @entries.flat_map { |e| [e.department_id, e.job_grade_id] }.compact.uniq
    @lookup_names = WkCrmEnumeration.where(:id => lookup_ids).pluck(:id, :name).to_h
    @entry = WkCrmEnumeration.new(:enum_type => @enum_type)
    if @enum_type == 'DP'
      @department_tree = WkOrgTree.build(@entries)
      @department_counts = WkUser.where.not(:department_id => nil).group(:department_id).count
      head_ids = @entries.map(&:head_employee_id).compact.uniq
      @head_names = User.where(:id => head_ids).pluck(:id, :firstname, :lastname)
                        .each_with_object({}) { |(id, first, last), out| out[id] = "#{first} #{last}".strip }
    end
  end

  def new
    @enum_type = params[:type].to_s
    @org_tab = tab_for(@enum_type)
    @entry = WkCrmEnumeration.new(:enum_type => @enum_type, :active => true)
    load_form_lookups
    render :action => 'form'
  end

  def edit
    @enum_type = params[:type].to_s
    @org_tab = tab_for(@enum_type)
    @entry = WkCrmEnumeration.find_by(:id => params[:id], :enum_type => @enum_type)
    if @entry.nil?
      render_404
      return
    end
    load_form_lookups
    render :action => 'form'
  end

  # Locations master data: the scrap location list with its country and time zone.
  def locations
    @org_tab = 'locations'
    @locations = WkLocation.order(:name).to_a
  end

  def location_new
    @org_tab = 'locations'
    @location = WkLocation.new(:active => true)
    load_location_lookups
    render :action => 'location_form'
  end

  def location_edit
    @org_tab = 'locations'
    @location = WkLocation.find_by(:id => params[:id])
    if @location.nil?
      render_404
      return
    end
    load_location_lookups
    render :action => 'location_form'
  end

  def location_save
    location = params[:id].present? ? WkLocation.find_by(:id => params[:id]) : WkLocation.new
    if location.nil?
      render_404
      return
    end
    attrs = params[:item] || {}
    location.name = attrs[:name].to_s.strip
    location.code = attrs[:code].to_s.strip.presence
    location.country_code = attrs[:country_code].to_s.strip.presence
    location.time_zone = attrs[:time_zone].presence
    location.address = attrs[:address]
    location.active = attrs[:active].to_s != '0'
    location.location_type_id ||= WkCrmEnumeration.where(:enum_type => 'LT').order(:id).pluck(:id).first
    if location.save
      flash[:notice] = l(:notice_successful_update)
    else
      flash[:error] = location.errors.full_messages.join('<br>')
    end
    redirect_to :action => 'locations'
  end

  # Skills master data: the SK enumerations.
  def skills
    @org_tab = 'skills'
    @enum_type = 'SK'
    @title = l(TITLES['SK'])
    @entries = WkCrmEnumeration.where(:enum_type => 'SK').order(:position, :name).to_a
    @entry = WkCrmEnumeration.new(:enum_type => 'SK')
  end

  def save
    @enum_type = params[:type].to_s
    entry = params[:id].present? ? WkCrmEnumeration.find_by(:id => params[:id], :enum_type => @enum_type) : WkCrmEnumeration.new(:enum_type => @enum_type)
    if entry.nil?
      render_404
      return
    end
    attrs = params[:entry] || {}
    entry.name = attrs[:name].to_s.strip
    entry.position = attrs[:position].to_s.strip.presence
    entry.code = attrs[:code].to_s.strip.presence if entry.respond_to?(:code=)
    entry.department_id = attrs[:department_id].presence if entry.respond_to?(:department_id=)
    entry.job_grade_id = attrs[:job_grade_id].presence if entry.respond_to?(:job_grade_id=)
    entry.kind = attrs[:kind].presence if entry.respond_to?(:kind=)
    entry.head_employee_id = attrs[:head_employee_id].presence if entry.respond_to?(:head_employee_id=)
    entry.cost_center_id = attrs[:cost_center_id].presence if entry.respond_to?(:cost_center_id=)
    entry.rank = attrs[:rank].presence if entry.respond_to?(:rank=)
    entry.active = attrs[:active].to_s != '0'
    entry.enum_type = @enum_type
    if entry.save
      flash[:notice] = l(:notice_successful_update)
      redirect_to :action => 'index', :type => @enum_type
    else
      flash[:error] = entry.errors.full_messages.join('<br>')
      @enum_type = entry.enum_type
      @org_tab = tab_for(@enum_type)
      @entry = entry
      load_form_lookups
      render :action => 'form'
    end
  end

  def destroy
    entry = WkCrmEnumeration.find_by(:id => params[:id], :enum_type => params[:type].to_s)
    entry.destroy if entry
    flash[:notice] = l(:notice_successful_delete)
    redirect_to :action => 'index', :type => params[:type].to_s
  end

  private

  def tab_for(enum_type)
    { 'DP' => 'departments', 'PS' => 'positions', 'JG' => 'job_grades', 'CC' => 'cost_centers',
      'SK' => 'skills' }[enum_type.to_s]
  end

  def load_form_lookups
    @departments = WkCrmEnumeration.where(:enum_type => 'DP', :active => true).order(:position, :name).to_a
    @job_grades = WkCrmEnumeration.where(:enum_type => 'JG', :active => true).order(:rank, :name).to_a
    @cost_centers = WkCrmEnumeration.where(:enum_type => 'CC', :active => true).order(:name).to_a
    @users = User.active.order(:firstname, :lastname).to_a
  end

  def load_location_lookups
    @time_zones = ActiveSupport::TimeZone.all.map { |zone| [zone.to_s, zone.name] }
  end

  def check_org_perm
    render_403 unless validateERPPermission('A_EMP')
  end
end
