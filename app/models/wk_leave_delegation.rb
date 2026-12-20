class WkLeaveDelegation < ApplicationRecord
  SCOPES = %w[all team].freeze

  belongs_to :approver, :class_name => 'User', :foreign_key => 'approver_id'
  belongs_to :deputy, :class_name => 'User', :foreign_key => 'deputy_id'
  belongs_to :created_by, :class_name => 'User', :foreign_key => 'created_by_user_id', :optional => true

  validates_presence_of :approver_id, :deputy_id, :starts_on, :ends_on
  validates_inclusion_of :scope, :in => SCOPES
  validate :deputy_is_not_approver
  validate :ends_after_starts

  scope :current, -> { where('starts_on <= ? AND ends_on >= ?', Date.current, Date.current) }

  def active?
    starts_on.present? && ends_on.present? && starts_on <= Date.current && ends_on >= Date.current
  end

  def scope_label
    scope == 'team' ? 'Team members only' : 'All leave requests'
  end

  private

  def deputy_is_not_approver
    if approver_id.present? && approver_id == deputy_id
      errors.add(:deputy_id, 'must be a different person from the approver')
    end
  end

  def ends_after_starts
    if starts_on.present? && ends_on.present? && ends_on < starts_on
      errors.add(:ends_on, 'must be on or after the start date')
    end
  end
end
