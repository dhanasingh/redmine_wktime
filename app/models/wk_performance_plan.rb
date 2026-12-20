class WkPerformancePlan < ApplicationRecord
  STATUSES = %w[active completed cancelled].freeze
  belongs_to :employee, :class_name => 'User', :foreign_key => 'employee_id'
  belongs_to :manager, :class_name => 'User', :foreign_key => 'manager_employee_id', :optional => true
  has_many :objectives, -> { order(:position, :id) }, :class_name => 'WkPerformancePlanObjective',
                                                      :foreign_key => 'plan_id', :dependent => :destroy
  has_many :checkpoints, -> { order(:review_on, :id) }, :class_name => 'WkPerformancePlanCheckpoint',
                                                        :foreign_key => 'plan_id', :dependent => :destroy
  OUTCOMES = %w[successful extended unsuccessful].freeze
  OUTCOME_LABELS = { 'successful' => :label_wk_plan_outcome_successful, 'extended' => :label_wk_plan_outcome_extended,
                     'unsuccessful' => :label_wk_plan_outcome_unsuccessful }.freeze
  validates_presence_of :employee_id, :title
  validates_inclusion_of :status, :in => STATUSES

  def start_date
    start_on || period_start
  end

  def end_date
    end_on || period_end
  end

  def manager_name
    manager.present? ? manager.name : employee&.parent_id.present? ? User.where(:id => employee.parent_id).pluck(:first_name).first.to_s : ''
  end

  def self.outcome_options
    OUTCOMES.map { |o| [I18n.t(OUTCOME_LABELS[o]), o] }
  end
end
