class WkExpensePayment < ApplicationRecord
  METHODS = %w[bank_transfer payroll cash card other].freeze

  belongs_to :report, :class_name => 'WkExpenseReport', :foreign_key => 'report_id'
  belongs_to :created_by, :class_name => 'User', :foreign_key => 'created_by_user_id', :optional => true

  validates_presence_of :report_id
  validates_numericality_of :amount, :greater_than => 0
  validates_inclusion_of :payment_method, :in => METHODS, :allow_blank => true

  scope :recent, -> { order(:paid_on => :desc, :id => :desc) }

  def method_label
    return '' if payment_method.blank?
    I18n.t("label_wk_expense_method_#{payment_method}", :default => payment_method.to_s.capitalize)
  end
end
