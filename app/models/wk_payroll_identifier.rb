class WkPayrollIdentifier < ApplicationRecord
  KINDS = %w[tax_id ss_id bank_account pension_id].freeze
  belongs_to :user
  validates_presence_of :user_id, :kind, :value
  validates_inclusion_of :kind, :in => KINDS
  validates_uniqueness_of :kind, :scope => :user_id
end
