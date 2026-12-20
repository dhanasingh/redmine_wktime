class WkHolidayAssignment < ApplicationRecord
  TARGET_KINDS = %w[organization country region location department group employee
                     global employment_type].freeze
  ROLES = %w[primary additional].freeze

  belongs_to :holiday_calendar, :class_name => 'WkHolidayCalendar'
  belongs_to :created_by, :class_name => 'User', :foreign_key => 'created_by_user_id', :optional => true

  validates_presence_of :holiday_calendar_id
  validates_inclusion_of :target_kind, :in => TARGET_KINDS

  scope :active, -> { where(:active => true) }

  def role_label
    assignment_role.to_s == 'additional' ? I18n.t(:label_wk_additional) : I18n.t(:label_wk_main_calendar)
  end

  # The scraped "Assigned to" cell: "<Kind>: <name>".
  def target_label
    kind = case target_kind
           when 'global', 'organization' then I18n.t(:label_wk_whole_organization)
           when 'country' then I18n.t(:label_wk_target_label, :kind => I18n.t(:label_wk_country), :name => target_value)
           when 'region' then I18n.t(:label_wk_target_label, :kind => I18n.t(:label_wk_region), :name => target_value)
           when 'department' then I18n.t(:label_wk_target_label, :kind => I18n.t(:label_wk_department), :name => named(WkCrmEnumeration, 'DP', target_id))
           when 'location' then I18n.t(:label_wk_target_label, :kind => I18n.t(:label_wk_location), :name => named(WkLocation, nil, target_id))
           when 'group' then I18n.t(:label_wk_target_label, :kind => I18n.t(:label_wk_hr_group), :name => named(WkHolidayGroup, nil, target_id))
           when 'employee' then I18n.t(:label_wk_target_label, :kind => I18n.t(:label_wk_employee_singular), :name => named(User, nil, target_id))
           when 'employment_type' then I18n.t(:label_wk_target_label, :kind => I18n.t(:label_wk_employment_type), :name => target_value)
           else target_value.to_s
           end
    kind
  end

  def named(model, enum_type, id)
    scope = enum_type.present? ? model.where(:enum_type => enum_type) : model
    record = scope.where(:id => id).first
    return '' if record.nil?
    record.respond_to?(:name) ? record.name.to_s : record.name.to_s
  end

  def applies_to?(wk_user)
    return false if wk_user.nil?
    case target_kind
    when 'global', 'organization' then true
    when 'country', 'region'
      address = WkLocation.where(:id => wk_user.location_id).first&.address
      return false if address.nil?
      target_kind == 'country' ? address.country.to_s == target_value.to_s : address.state.to_s == target_value.to_s
    when 'group' then WkHolidayGroupMember.where(:holiday_group_id => target_id, :user_id => wk_user.user_id).exists?
    when 'department' then wk_user.department_id.to_i == target_id.to_i
    when 'location' then wk_user.location_id.to_i == target_id.to_i
    when 'employment_type' then wk_user.employment_type.to_s == target_value.to_s
    when 'employee' then wk_user.user_id.to_i == target_id.to_i
    else false
    end
  end
end
