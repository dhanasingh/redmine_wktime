class WkAnnouncement < ApplicationRecord
  STATUSES = %w[draft scheduled published expired].freeze
  AUDIENCE_KINDS = %w[all department location project group manager].freeze

  belongs_to :created_by, :class_name => 'User', :foreign_key => 'created_by_user_id', :optional => true
  has_many :audiences, :class_name => 'WkAnnouncementAudience', :foreign_key => 'announcement_id', :dependent => :destroy
  has_many :acknowledgements, :class_name => 'WkAnnouncementAcknowledgement', :foreign_key => 'announcement_id', :dependent => :destroy

  validates_presence_of :title
  validates_inclusion_of :audience_kind, :in => AUDIENCE_KINDS
  validates_inclusion_of :status, :in => STATUSES

  before_update :bump_version, :if => :changed?

  def bump_version
    self.version = version.to_i + 1
  end

  scope :published_now, -> { where(:status => 'published').where('publish_at IS NULL OR publish_at <= ?', Time.current).where('expires_at IS NULL OR expires_at > ?', Time.current) }
  scope :manageable, -> { order(:publish_at => :desc, :id => :desc) }

  def published?
    status == 'published' && (publish_at.nil? || publish_at <= Time.current) && (expires_at.nil? || expires_at > Time.current)
  end

  def expired?
    expires_at.present? && expires_at <= Time.current
  end

  def status_label
    return 'Published' if published?
    return 'Expired' if expired?
    'Scheduled' if status == 'scheduled'
  end

  def audience_user_ids
    return User.active.pluck(:id) if audience_kind == 'all'
    ids = []
    audiences.each do |a|
      case a.audience_type
      when 'department' then ids.concat(WkUser.where(:department_id => a.audience_id).pluck(:user_id))
      when 'location' then ids.concat(WkUser.where(:location_id => a.audience_id).pluck(:user_id))
      when 'project'
        project = Project.find_by(:id => a.audience_id)
        ids.concat(project.members.pluck(:user_id)) if project
      when 'group'
        group = Group.find_by(:id => a.audience_id)
        ids.concat(group.user_ids) if group
      when 'manager'
        ids.concat(User.where(:parent_id => a.audience_id).pluck(:id))
        ids << a.audience_id.to_i
      end
    end
    ids.compact.uniq
  end

  def visible_to?(user)
    return false unless user.present?
    return false unless published?
    return true if audience_kind == 'all'
    return true if user.admin?
    audience_user_ids.include?(user.id)
  end

  def acknowledged_by?(user)
    return false if user.nil?
    current_acknowledgements.exists?(:user_id => user.id)
  end

  def acknowledgement_pending_for?(user)
    requires_acknowledgement && visible_to?(user) && !acknowledged_by?(user)
  end

  # The version acknowledgements are counted against. A new announcement is
  # version 1; every change bumps it.
  def current_version
    version.to_i <= 0 ? 1 : version.to_i
  end

  # Acknowledgements of the current version only. Earlier versions stay in the
  # history but no longer count.
  def current_acknowledgements
    acknowledgements.where(:version => current_version)
  end

  def acknowledge!(user)
    return nil if user.nil? || acknowledged_by?(user)
    acknowledgements.create(:user_id => user.id, :version => current_version, :acknowledged_at => Time.current)
  end

  # "Ask everyone to acknowledge again": creates the next version, so the
  # earlier acknowledgements stop counting while staying in the history.
  def request_reacknowledgement!
    update_column(:version, current_version + 1)
  end
end
