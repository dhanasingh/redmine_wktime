class WkTrainingAssignment < ApplicationRecord
  STATUSES = %w[assigned in_progress completed expired].freeze

  belongs_to :training, :class_name => 'WkTraining', :foreign_key => 'training_id'
  belongs_to :user
  belongs_to :assigned_by, :class_name => 'User', :foreign_key => 'assigned_by_user_id', :optional => true

  validates_presence_of :training_id, :user_id
  validates_inclusion_of :status, :in => STATUSES
  validates_uniqueness_of :training_id, :scope => :user_id

  before_save :set_completed_on

  scope :for_user, ->(user_id) { where(:user_id => user_id) }
  scope :completed, -> { where(:status => 'completed') }
  scope :pending, -> { where(:status => %w[assigned in_progress]) }

  def status_label
    status.to_s
  end

  def overdue?
    due_date.present? && !%w[completed expired].include?(status) && due_date < Date.current
  end

  private

  def set_completed_on
    if status == 'completed' && completed_on.blank?
      self.completed_on = Date.current
    elsif status != 'completed'
      self.completed_on = nil
    end
  end
end
