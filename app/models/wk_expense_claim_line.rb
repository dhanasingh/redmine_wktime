class WkExpenseClaimLine < ApplicationRecord
  # The policy finding of this line against a policy: a message when a limit of
  # the matching rule is exceeded, nil otherwise.
  def policy_finding(policy)
    return nil if policy.nil?
    rule = policy.rule_for(category_id)
    return nil if rule.nil?
    line_amount = amount.to_f
    if rule.receipt_above.present? && line_amount > rule.receipt_above.to_f && receipts.blank?
      return I18n.t(:label_wk_expense_receipt_required_above, :amount => format('%.2f', rule.receipt_above.to_f))
    end
    if rule.per_item_limit.present? && line_amount > rule.per_item_limit.to_f
      return I18n.t(:label_wk_expense_limit_exceeded, :limit => format('%.2f', rule.per_item_limit.to_f))
    end
    nil
  end

  belongs_to :report, :class_name => 'WkExpenseReport', :foreign_key => 'report_id'
  belongs_to :category, :class_name => 'WkExpenseCategory', :foreign_key => 'category_id', :optional => true

  validates_presence_of :report_id
  validates_numericality_of :amount, :greater_than_or_equal_to => 0, :allow_nil => true

  scope :ordered, -> { order(:spent_on, :id) }

  # Keeps the claim total in step with its lines.
  def self.rollup(report_id)
    report = WkExpenseReport.find_by(:id => report_id)
    return nil if report.nil?
    total = where(:report_id => report_id).sum(:amount).to_f
    report.update_columns(:total => total, :outstanding => total)
    report
  end
end
