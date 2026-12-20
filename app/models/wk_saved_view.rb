# A named set of list filters an employee can save and re-open ("Save these
# filters as a view"). Shared views are visible to everyone who can see the list.
class WkSavedView < ApplicationRecord
  validates_presence_of :user_id, :view_key, :name

  scope :for_key, ->(key) { where(:view_key => key) }
  scope :visible_to, ->(user) { where('user_id = ? OR shared = ?', user.id, true) }
end
