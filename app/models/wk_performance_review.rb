class WkPerformanceReview < ApplicationRecord
  KINDS = %w[self manager peer].freeze
  STATUSES = %w[draft submitted acknowledged].freeze
  ASSESSMENT_FIELDS = %w[achievements strengths improvement_areas skills_acquired training_completed career_goals comments].freeze

  belongs_to :cycle, :class_name => 'WkPerformanceCycle', :foreign_key => 'cycle_id', :optional => true
  belongs_to :employee, :class_name => 'User', :foreign_key => 'employee_id'
  belongs_to :reviewer, :class_name => 'User', :foreign_key => 'reviewer_id', :optional => true
  belongs_to :template, :class_name => 'WkPerformanceTemplate', :foreign_key => 'template_id', :optional => true
  has_many :answers, :class_name => 'WkPerformanceReviewAnswer', :foreign_key => 'review_id', :dependent => :destroy
  has_many :attachments, -> { where(:container_type => 'WkPerformanceReview') }, :class_name => 'Attachment', :foreign_key => 'container_id', :dependent => :destroy

  validates_presence_of :employee_id
  validates_inclusion_of :kind, :in => KINDS
  validates_inclusion_of :status, :in => STATUSES
  validate :rating_within_template_scale
  scope :recent, -> { order(:due_on => :desc, :id => :desc) }

  def rating_within_template_scale
    return if rating.blank?
    max = template.present? ? template.max_rating.to_i : 0
    max = 5 if max <= 0
    return if rating.to_f >= 1 && rating.to_f <= max
    errors.add(:rating, I18n.t(:error_wk_perf_rating_range, :max => max))
  end

  def submitted?
    status != 'draft'
  end

  STEP_LABELS = { 'draft' => :label_wk_stage_self_assessment,
                  'submitted' => :label_wk_stage_manager_assessment,
                  'acknowledged' => :label_wk_stage_acknowledged }.freeze

  # The stage in the scraped words ('Self review', 'Manager review', ...).
  def stage_label
    I18n.t(WkDashboardMetrics::REVIEW_KIND_LABELS[kind.to_s] || :label_wk_review_kind_self)
  end

  # The workflow step the review is sitting at, in the scraped words.
  def step_label
    I18n.t(STEP_LABELS[status.to_s] || :label_wk_stage_self_assessment)
  end

  # Score of this review: weighted average of the numeric answers, normalised to
  # 0-100 by the template rating scale. Falls back to the overall rating when no
  # answer is numeric.
  def computed_score
    scale = template.present? ? template.max_rating.to_i : 0
    scale = 5 if scale <= 0
    weighted = score_pairs
    average =
      if weighted.empty?
        rating.blank? ? nil : rating.to_f
      else
        total_weight = weighted.sum { |_, weight| weight }
        total_weight <= 0 ? nil : weighted.sum { |value, weight| value * weight } / total_weight
      end
    return nil if average.nil?
    ((average / scale) * 100.0).round(2)
  end

  def recompute_score!
    update_column(:score, computed_score)
  end

  # Numeric answers count at face value; a yes/no question counts as the top of
  # the scale for yes and zero for no. Free text has no objective value and is
  # not scored.
  def score_pairs
    pairs = []
    answers.each do |answer|
      value = answer_value(answer)
      next if value.nil?
      weight = answer.question.present? ? answer.question.weight.to_f : 1.0
      weight = 1.0 if weight <= 0
      pairs << [value, weight]
    end
    pairs
  end

  def answer_value(answer)
    text = answer.text.to_s.strip
    return nil if text.empty?
    kind = answer.question.present? ? answer.question.kind.to_s : ''
    if kind == 'yes_no'
      lowered = text.downcase
      return scale_top if %w[yes y true 1].include?(lowered)
      return 0.0 if %w[no n false 0].include?(lowered)
      return nil
    end
    numeric_value(text)
  end

  def scale_top
    scale = template.present? ? template.max_rating.to_i : 0
    scale <= 0 ? 5.0 : scale.to_f
  end

  # Parses a plain decimal number without touching the database or eval.
  def numeric_value(text)
    seen_dot = false
    seen_digit = false
    text.each_char do |char|
      if char >= '0' && char <= '9'
        seen_digit = true
      elsif char == '.' && !seen_dot
        seen_dot = true
      else
        return nil
      end
    end
    seen_digit ? text.to_f : nil
  end
end
