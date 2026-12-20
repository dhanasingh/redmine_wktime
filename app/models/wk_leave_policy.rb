class WkLeavePolicy < ApplicationRecord
  ACCRUAL_METHODS = %w[annual monthly none].freeze
  PRORATION = %w[none monthly none_by_start].freeze

  belongs_to :leave_type, :class_name => 'Issue', :foreign_key => 'leave_type_id', :optional => true
  belongs_to :created_by, :class_name => 'User', :foreign_key => 'created_by_user_id', :optional => true

  validates_presence_of :name
  validates_inclusion_of :accrual_method, :in => ACCRUAL_METHODS

  scope :active_on, ->(date) do
    where('(effective_from IS NULL OR effective_from <= ?) AND (effective_to IS NULL OR effective_to >= ?)', date, date)
  end
  scope :ordered, -> { order(:priority => :asc, :id => :asc) }

  def employment_type_list
    employment_types.to_s.split(',').reject(&:blank?)
  end

  def location_id_list
    location_ids.to_s.split(',').reject(&:blank?).map(&:to_i)
  end

  def department_id_list
    department_ids.to_s.split(',').reject(&:blank?).map(&:to_i)
  end
end
