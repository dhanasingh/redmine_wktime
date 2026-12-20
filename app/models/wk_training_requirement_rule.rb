class WkTrainingRequirementRule < ApplicationRecord
  TARGET_KINDS = %w[global department position location employment_type employee].freeze
  DUE_KINDS = %w[none from_hire fixed_date].freeze

  belongs_to :training, :class_name => 'WkTraining'
  belongs_to :created_by, :class_name => 'User', :foreign_key => 'created_by_user_id', :optional => true

  validates_presence_of :name, :training_id
  validates_inclusion_of :target_kind, :in => TARGET_KINDS
  validates_inclusion_of :due_kind, :in => DUE_KINDS

  scope :active, -> { where(:active => true) }

  def target_id_list
    target_ids.to_s.split(',').reject(&:blank?).map(&:to_i)
  end

  # Departments with their child departments when the rule covers them.
  def department_id_list
    ids = target_id_list
    return ids unless include_subdepartments?
    children = WkCrmEnumeration.where(:enum_type => 'DP', :department_id => ids).pluck(:id)
    (ids + children).uniq
  end

  def applies_to?(wk_user)
    return false if wk_user.nil?
    return false if employment_type.present? && wk_user.employment_type.to_s != employment_type.to_s
    case target_kind
    when 'global' then true
    when 'department' then department_id_list.include?(wk_user.department_id.to_i)
    when 'position' then target_id_list.include?(wk_user.position_id.to_i)
    when 'location' then target_id_list.include?(wk_user.location_id.to_i)
    when 'employment_type' then wk_user.employment_type.to_s == target_value.to_s
    when 'employee' then target_id_list.include?(wk_user.user_id.to_i)
    else false
    end
  end

  def due_on_for(user)
    case due_kind
    when 'fixed_date' then due_on
    when 'from_hire'
      join_date = WkUser.where(:user_id => user.id).pluck(:join_date).first
      return nil if join_date.nil?
      join_date.to_date + due_days.to_i
    end
  end

  def self.for_user(user)
    return [] if user.nil?
    wk_user = WkUser.find_by(:user_id => user.id)
    active.order(:id).to_a.select { |rule| rule.applies_to?(wk_user) }
  end

  def self.training_ids_for(user)
    for_user(user).map(&:training_id).uniq
  end
end
