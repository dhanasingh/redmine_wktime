class WkRecruitmentCandidate < ApplicationRecord
  SOURCES = %w[referral agency website internal other].freeze

  has_many :applications, :class_name => 'WkRecruitmentApplication', :foreign_key => 'candidate_id', :dependent => :destroy

  validates_presence_of :first_name, :last_name
  validates_inclusion_of :source, :in => SOURCES, :allow_blank => true
  scope :recent, -> { order(:id => :desc) }

  def name
    "#{first_name} #{last_name}".strip
  end
end
