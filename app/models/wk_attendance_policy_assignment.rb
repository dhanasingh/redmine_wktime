# Where an attendance policy applies: the whole organization, a department or a
# location, from a date.
class WkAttendancePolicyAssignment < ApplicationRecord
  TARGET_KINDS = %w[organization department location].freeze
  belongs_to :policy, :class_name => 'WkAttendancePolicy', :foreign_key => 'policy_id'
  scope :active, -> { where(:active => true) }

  def target_label
    case target_kind
    when 'department' then WkCrmEnumeration.where(:id => target_id).pluck(:name).first.to_s
    when 'location' then WkLocation.where(:id => target_id).pluck(:name).first.to_s
    else 'Whole organization'
    end
  end
end
