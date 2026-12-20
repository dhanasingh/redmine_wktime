class WkExpenseCategory < ApplicationRecord
  KINDS = %w[expense allowance advance].freeze
  STATUSES = %w[active inactive].freeze
  validates_presence_of :name
  validates_inclusion_of :kind, :in => KINDS
  validates_inclusion_of :status, :in => STATUSES
end
