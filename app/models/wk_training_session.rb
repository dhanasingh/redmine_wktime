class WkTrainingSession < ApplicationRecord
  STATUSES = %w[scheduled completed cancelled].freeze
  belongs_to :training, :class_name => 'WkTraining', :foreign_key => 'training_id'
  validates_presence_of :training_id, :starts_at
  validates_inclusion_of :status, :in => STATUSES

  def enrolled_count
    WkTrainingAssignment.where(:training_id => training_id).count
  end
end
