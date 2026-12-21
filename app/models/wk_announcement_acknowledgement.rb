class WkAnnouncementAcknowledgement < ApplicationRecord
  belongs_to :announcement, :class_name => 'WkAnnouncement', :foreign_key => 'announcement_id'
  belongs_to :user
  validates_presence_of :announcement_id, :user_id
  validates_uniqueness_of :user_id, :scope => [:announcement_id, :version]
end
