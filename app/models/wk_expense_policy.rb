class WkExpensePolicy < ApplicationRecord
  SCOPE_KINDS = %w[global department location job_grade employee].freeze
  STATUSES = %w[active inactive].freeze
  validates_presence_of :name
  validates_inclusion_of :scope_kind, :in => SCOPE_KINDS
  validates_inclusion_of :status, :in => STATUSES

  has_many :rules, :class_name => 'WkExpensePolicyRule', :foreign_key => 'policy_id', :dependent => :destroy

  scope :active, -> { where(:status => 'active') }

  # The rule that applies to a category: the category rule when one exists,
  # otherwise the policy-wide rule (category_id empty).
  def rule_for(category_id)
    rules.to_a.detect { |r| r.category_id.to_i == category_id.to_i } ||
      rules.to_a.detect { |r| r.category_id.blank? }
  end

  # Lowest priority number wins; only policies in force on the claim date and
  # matching the employee are considered.
  def self.resolve_for(user, date = Date.current)
    return nil if user.nil?
    active.order(:priority => :asc, :id => :asc).to_a.detect { |p| p.effective_on?(date) && p.applies_to?(user) }
  end

  def effective_on?(date)
    (effective_from.nil? || effective_from <= date) && (effective_to.nil? || effective_to >= date)
  end

  def applies_to?(user)
    return true if scope_kind == 'global'
    return false if scope_id.blank?
    case scope_kind
    when 'employee'
      scope_id.to_i == user.id.to_i
    when 'department'
      wk = WkUser.where(:user_id => user.id).first
      return false if wk.nil?
      ids = [scope_id.to_i]
      ids += WkCrmEnumeration.where(:enum_type => 'DP', :department_id => scope_id.to_i).pluck(:id) if include_subdepartments
      ids.include?(wk.department_id.to_i)
    when 'location'
      wk = WkUser.where(:user_id => user.id).first
      wk.present? && wk.location_id.to_i == scope_id.to_i
    when 'job_grade'
      wk = WkUser.where(:user_id => user.id).first
      wk.present? && wk.job_grade_id.to_i == scope_id.to_i
    else
      false
    end
  end

  def duplicate_claim?(user, title)
    return false unless block_duplicates
    WkExpenseReport.where(:user_id => user.id, :title => title.to_s).exists?
  end

  # The approval chain shown on the expense setup page: one threshold row with
  # the steps that follow it. Amounts come from the plugin settings.
  def self.approval_chain
    threshold = begin
      (Setting.plugin_redmine_wktime || {})['wktime_expense_approval_threshold'].to_f
    rescue StandardError
      0.0
    end
    steps = [I18n.t(:label_wk_expense_approval_line_manager), I18n.t(:label_wk_expense_approval_finance)]
    [{ :amount => threshold, :steps => steps }]
  end

  def self.scope_options
    options = { 'global' => [] }
    options['department'] = WkCrmEnumeration.where(:enum_type => 'DP').order(:name).pluck(:name, :id)
    options['location'] = WkLocation.order(:name).pluck(:name, :id)
    options['job_grade'] = WkCrmEnumeration.where(:enum_type => 'JG').order(:name).pluck(:name, :id)
    options['employee'] = User.active.order(:firstname, :lastname).map { |u| [u.name, u.id] }
    options
  end

end
