class WkOnboardingTask < ApplicationRecord
  STATUSES = %w[pending in_progress completed skipped cancelled].freeze

  belongs_to :user
  belongs_to :created_by, :class_name => 'User', :foreign_key => 'created_by_user_id', :optional => true

  validates_presence_of :name, :user_id
  validates_inclusion_of :status, :in => STATUSES

  scope :for_user, ->(user_id) { where(:user_id => user_id).order(:position, :id) }
  scope :open_tasks, -> { where(:status => %w[pending in_progress]) }

  before_save :set_completed_on

  def progress_percent
    STATUSES.index(status).to_i * 50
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
