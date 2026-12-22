class WkTraining < ApplicationRecord
  DELIVERIES = %w[classroom online self_paced external].freeze

  validates_presence_of :name

  belongs_to :created_by, :class_name => 'User', :foreign_key => 'created_by_user_id', :optional => true
  has_many :assignments, :class_name => 'WkTrainingAssignment', :foreign_key => 'training_id', :dependent => :destroy
  has_many :users, :through => :assignments

  scope :active_courses, -> { where(:active => true).order(:name) }
  scope :mandatory, -> { where(:is_mandatory => true).order(:name) }

  def prerequisite_ids
    prerequisites.to_s.split(',').reject(&:blank?).map(&:to_i)
  end

  def status_for(user)
    assignments.where(:user_id => user.id).first
  end
end
