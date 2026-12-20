class WkAnnouncementAudience < ApplicationRecord
  TYPES = %w[department location project group manager].freeze
  belongs_to :announcement, :class_name => 'WkAnnouncement', :foreign_key => 'announcement_id'
  validates_inclusion_of :audience_type, :in => TYPES
  validates_presence_of :audience_id

  def audience_label
    case audience_type
    when 'department'
      entry = WkCrmEnumeration.find_by(:id => audience_id, :enum_type => 'DP')
      entry ? entry.name : "Department ##{audience_id}"
    when 'location'
      entry = WkLocation.find_by(:id => audience_id)
      entry ? entry.name : "Location ##{audience_id}"
    when 'project'
      entry = Project.find_by(:id => audience_id)
      entry ? entry.name : "Project ##{audience_id}"
    when 'group'
      entry = Group.find_by(:id => audience_id)
      entry ? entry.name : "Group ##{audience_id}"
    when 'manager'
      entry = User.find_by(:id => audience_id)
      entry ? entry.name : "Manager ##{audience_id}"
    else
      audience_type.to_s
    end
  end
end
