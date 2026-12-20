class WkRecruitmentInterview < ApplicationRecord
  STATUSES = %w[scheduled completed cancelled no_show].freeze
  MODES = %w[video phone onsite].freeze

  belongs_to :application, :class_name => 'WkRecruitmentApplication', :foreign_key => 'application_id'

  validates_presence_of :application_id, :scheduled_at
  validates_inclusion_of :status, :in => STATUSES
  validates_inclusion_of :mode, :in => MODES, :allow_blank => true

  scope :ordered, -> { order(:scheduled_at, :id) }
  scope :scheduled, -> { where(:status => 'scheduled') }
  # Interviews still ahead of the candidate, soonest first.
  scope :upcoming, -> { scheduled.where('scheduled_at >= ?', Time.current).order(:scheduled_at, :id) }

  def candidate_name
    application&.candidate ? "#{application.candidate.first_name} #{application.candidate.last_name}".strip : ''
  end

  def requisition_title
    application&.requisition&.title.to_s
  end
end
