class WkannouncementController < WkbaseController
  menu_item :wkattendance
  include WktimeHelper

  before_action :require_login
  before_action :check_announcement_admin_perm, :only => [:new, :create, :edit, :update, :destroy, :acks, :status]

  def index
    @tab = params[:t_tab].presence || 'inbox'
    @is_hr_admin = validateERPPermission('A_EMP')
    @tab = 'inbox' if !@is_hr_admin && %w[manage drafts].include?(@tab)

    if @is_hr_admin && %w[manage drafts].include?(@tab)
      scope = WkAnnouncement.manageable
      scope = scope.where(:status => 'draft') if @tab == 'drafts'
      @announcements = scope.to_a
    else
      @announcements = WkAnnouncement.published_now.order(:publish_at => :desc, :id => :desc).to_a.select { |a| a.visible_to?(User.current) }
    end
    @pending_ack = @announcements.select { |a| a.acknowledgement_pending_for?(User.current) }
    @for_me = WkAnnouncement.published_now.order(:publish_at => :desc, :id => :desc).to_a.select { |a| a.visible_to?(User.current) }
  end

  def show
    @announcement = WkAnnouncement.find_by(:id => params[:id])
    if @announcement.nil? || !@announcement.visible_to?(User.current)
      render_403
      return
    end
    @acknowledged = @announcement.acknowledged_by?(User.current)
  end

  def new
    @announcement = WkAnnouncement.new(:audience_kind => 'all', :publish_mode => 'now')
    load_form_options
  end

  def edit
    @announcement = WkAnnouncement.find_by(:id => params[:id])
    if @announcement.nil?
      render_403
      return
    end
    load_form_options
  end

  def create
    @announcement = WkAnnouncement.new
    save_announcement
  end

  def update
    @announcement = WkAnnouncement.find_by(:id => params[:id])
    if @announcement.nil?
      render_403
      return
    end
    save_announcement
  end

  def destroy
    announcement = WkAnnouncement.find_by(:id => params[:id])
    if announcement.nil?
      flash[:error] = l(:notice_not_authorized)
    else
      announcement.destroy
      flash[:notice] = l(:notice_successful_delete)
    end
    redirect_to action: 'index', t_tab: 'manage'
  end

  def acknowledge
    announcement = WkAnnouncement.find_by(:id => params[:id])
    if announcement.nil? || !announcement.visible_to?(User.current)
      render_403
      return
    end
    if announcement.acknowledge!(User.current).present?
      flash[:notice] = l(:notice_wk_announcement_acknowledged)
    end
    redirect_to action: 'show', id: announcement.id
  end

  # Acknowledgement status: of one announcement when an id is given (employee,
  # department, status per person), of every announcement otherwise.
  def status
    if params[:id].present?
      @announcement = WkAnnouncement.find_by(:id => params[:id])
      if @announcement.nil?
        render_404
        return
      end
      acknowledged_ids = @announcement.current_acknowledgements.pluck(:user_id).uniq
      users = User.where(:id => @announcement.audience_user_ids).order(:firstname, :lastname).to_a
      @acknowledged = users.count { |u| acknowledged_ids.include?(u.id) }
      @total = users.size
      @rows = users.map { |u| { :user => u, :acknowledged => acknowledged_ids.include?(u.id) } }
      render :action => 'status'
      return
    end
    @rows = WkAnnouncement.manageable.map do |a|
      total = a.audience_user_ids.size
      acked = a.current_acknowledgements.pluck(:user_id).uniq.size
      { :announcement => a, :total => total, :acknowledged => acked, :pending => [total - acked, 0].max }
    end
    render :action => 'status_all'
  end

  def acks
    @announcement = WkAnnouncement.find_by(:id => params[:id])
    if @announcement.nil?
      render_403
      return
    end
    user_ids = @announcement.audience_user_ids
    @audience_users = User.where(:id => user_ids).order(:firstname, :lastname).to_a
    @acknowledgements = @announcement.current_acknowledgements.index_by(&:user_id)
    @acknowledged_users = @audience_users.select { |u| @acknowledgements.key?(u.id) }
    @pending_users = @audience_users.reject { |u| @acknowledgements.key?(u.id) }
  end

  private

  def check_announcement_admin_perm
    render_403 unless validateERPPermission('A_EMP')
  end

  def load_form_options
    @departments = WkCrmEnumeration.where(:enum_type => 'DP').order(:name).to_a
    @locations = WkLocation.order(:name).to_a
    @projects = Project.active.order(:name).to_a
    @groups = Group.order(:lastname).to_a
    @managers = User.active.order(:firstname, :lastname).to_a
    @selected = @announcement.audiences.map { |a| [a.audience_type, a.audience_id] }
  end

  def save_announcement
    attrs = params[:announcement] || {}
    @announcement.title = attrs[:title]
    @announcement.body = attrs[:body]
    @announcement.audience_kind = attrs[:audience_kind].presence || 'all'
    @announcement.publish_mode = attrs[:publish_mode].presence || 'now'
    @announcement.requires_acknowledgement = attrs[:requires_acknowledgement].to_s == '1'
    @announcement.send_email = attrs[:send_email].to_s == '1'
    @announcement.publish_at = parse_datetime(attrs[:publish_at])
    @announcement.expires_at = parse_datetime(attrs[:expires_at])
    @announcement.created_by_user_id = User.current.id if @announcement.new_record?

    if @announcement.audience_kind != 'all' && collect_audiences.empty?
      @announcement.errors.add(:base, l(:error_wk_announcement_no_audience))
      load_form_options
      render(@announcement.new_record? ? :new : :edit)
      return
    end

    if @announcement.publish_mode == 'now'
      @announcement.publish_at = Time.current
      @announcement.status = 'published'
    else
      @announcement.status = 'scheduled'
    end

    version_before = @announcement.current_version
    if @announcement.save
      sync_audiences(collect_audiences)
      request_reacknowledgement(version_before)
      send_announcement_email if @announcement.send_email
      flash[:notice] = l(:notice_successful_update)
      redirect_to action: 'index', t_tab: 'manage'
    else
      load_form_options
      render(@announcement.new_record? ? :new : :edit)
    end
  end

  # The "Ask everyone to acknowledge again" checkbox of the edit form: the
  # announcement moves to its next version, so earlier acknowledgements stop
  # counting but stay in the history. A save that already changed the text has
  # bumped the version, so no second bump is added.
  def request_reacknowledgement(version_before)
    return unless params[:reacknowledge].to_s == '1'
    if @announcement.current_version <= version_before
      @announcement.request_reacknowledgement!
    end
    WkHrAuditLog.record!('announcement.reacknowledgement_requested', nil,
                         { :announcement => @announcement.id, :version => @announcement.current_version })
  end

  def collect_audiences
    raw = params[:audiences].is_a?(ActionController::Parameters) ? params[:audiences].to_h : (params[:audiences] || {})
    result = []
    WkAnnouncementAudience::TYPES.each do |type|
      Array(raw[type]).reject(&:blank?).each { |id| result << [type, id.to_i] }
    end
    result.uniq
  end

  def sync_audiences(list)
    @announcement.audiences.destroy_all
    list.each { |type, id| @announcement.audiences.create(:audience_type => type, :audience_id => id) }
  end

  def send_announcement_email
    return unless ActionMailer::Base.perform_deliveries
    recipients = User.where(:id => @announcement.audience_user_ids).reject { |u| u.mail.blank? }
    recipients.each do |user|
      WkMailer.announcement_published(user, @announcement).deliver_now
    rescue StandardError => e
      Rails.logger.error "Announcement mail failed for user #{user.id}: #{e.message}"
    end
  end

  def parse_datetime(value)
    return nil if value.blank?
    Time.zone.parse(value.to_s) rescue nil
  end
end
