class WkEmploymentChange < ApplicationRecord
  FIELDS = %w[department position job_grade cost_center location employment_type employment_status fte manager].freeze
  REASONS = %w[transfer promotion manager_change status_change correction].freeze

  belongs_to :user
  belongs_to :created_by, :class_name => 'User', :foreign_key => 'created_by_user_id', :optional => true

  validates_presence_of :user_id, :effective_from, :field_name

  scope :recent, -> { order(:effective_from => :desc, :id => :desc) }
  scope :between, ->(from, to) { where(:effective_from => from..to) }

  # Writes one row per field that actually changed.
  def self.record(user_id, effective_from, reason, note, before_values, after_values, by_user_id)
    created = 0
    FIELDS.each do |field|
      old_value = before_values[field]
      new_value = after_values[field]
      next if old_value.to_s == new_value.to_s
      change = new(:user_id => user_id, :effective_from => effective_from || Date.current, :field_name => field,
                   :old_value => old_value.to_s, :new_value => new_value.to_s, :reason => reason.presence,
                   :note => note.presence, :created_by_user_id => by_user_id)
      created += 1 if change.save
    end
    created
  end
end
