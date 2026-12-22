class WkPerformanceCycle < ApplicationRecord
  STATUSES = %w[draft active calibration closed].freeze
  KINDS = %w[quarterly half_yearly annual custom].freeze
  ROUNDINGS = %w[nearest down up].freeze
  ANONYMITY = %w[named employee all].freeze
  FEEDBACK_RELATIONS = %w[peer manager subordinate cross_functional].freeze
  has_many :reviews, :class_name => 'WkPerformanceReview', :foreign_key => 'cycle_id', :dependent => :destroy
  has_many :goals, :class_name => 'WkPerformanceGoal', :foreign_key => 'cycle_id', :dependent => :nullify

  validates_presence_of :name
  validates_inclusion_of :status, :in => STATUSES

  belongs_to :template, :class_name => 'WkPerformanceTemplate', :foreign_key => 'template_id', :optional => true

  def assessed_count
    reviews.where.not(:rating => nil).count
  end

  def kind_label
    I18n.t(KIND_LABELS[kind.to_s] || :label_wk_cycle_kind_annual)
  end

  def relation_list
    feedback_relations.to_s.split(',').reject(&:blank?)
  end

  def department_id_list
    department_ids.to_s.split(',').reject(&:blank?).map(&:to_i)
  end

  # The workflow line of the cycle page: the stages the cycle runs through.
  def workflow_label
    [I18n.t(:label_wk_stage_self_assessment), I18n.t(:label_wk_stage_manager_assessment),
     I18n.t(:label_wk_stage_calibration), I18n.t(:label_wk_stage_shared),
     I18n.t(:label_wk_stage_acknowledged)].join(' → ')
  end

  def scoring_label
    I18n.t(:label_wk_cycle_scoring_line, :goal_weight => kpi_weight.to_f.round(2).to_s.sub(/\.0+$/, ''),
                                        :competency_weight => competency_weight.to_f.round(2).to_s.sub(/\.0+$/, ''))
  end

  def participants_label
    ids = department_id_list
    return I18n.t(:label_wk_whole_organization) if ids.empty?
    names = WkCrmEnumeration.where(:id => ids).order(:name).pluck(:name)
    names.join(', ')
  end

  KIND_LABELS = { 'quarterly' => :label_wk_cycle_kind_quarterly, 'half_yearly' => :label_wk_cycle_kind_half_yearly,
                  'annual' => :label_wk_cycle_kind_annual, 'custom' => :label_wk_cycle_kind_custom }.freeze
end
