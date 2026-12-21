class WkPayrollExport < ApplicationRecord
  ADAPTERS = %w[csv json mapped_csv].freeze

  belongs_to :period, :class_name => 'WkPayrollPeriod', :foreign_key => 'period_id'
  belongs_to :created_by, :class_name => 'User', :foreign_key => 'created_by_user_id', :optional => true

  validates_presence_of :period_id
  validates_inclusion_of :adapter, :in => ADAPTERS

  scope :recent, -> { order(:id => :desc) }

  def adapter_label
    I18n.t("label_wk_payroll_adapter_#{adapter}", :default => adapter.to_s.upcase)
  end
end
