class WkLeaveFlow < ApplicationRecord
  PURPOSES = %w[request cancellation].freeze
  STATUSES = %w[active inactive].freeze

  has_many :steps, -> { order(:position) }, :class_name => 'WkLeaveFlowStep', :foreign_key => 'flow_id', :dependent => :destroy

  accepts_nested_attributes_for :steps, :allow_destroy => true

  validates_presence_of :name
  validates_inclusion_of :purpose, :in => PURPOSES
  validates_inclusion_of :status, :in => STATUSES

  def leave_type_id_list
    leave_type_ids.to_s.split(',').reject(&:blank?).map(&:to_i)
  end
end
