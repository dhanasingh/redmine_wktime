class WkLeaveLedgerEntry < ApplicationRecord
  ENTRY_TYPES = %w[entitlement taken adjustment opening carry_over].freeze
  ADJUST_KINDS = %w[adjustment opening].freeze

  belongs_to :user
  belongs_to :leave_type, :class_name => 'Issue', :foreign_key => 'leave_type_id', :optional => true
  belongs_to :created_by, :class_name => 'User', :foreign_key => 'created_by_user_id', :optional => true

  validates_presence_of :user_id, :leave_type_id, :entry_date
  validates_inclusion_of :entry_type, :in => ENTRY_TYPES
  validates_numericality_of :days

  scope :for_pair, ->(user_id, leave_type_id) { where(:user_id => user_id, :leave_type_id => leave_type_id) }
  scope :chronological, -> { order(:entry_date => :asc, :id => :asc) }

  def self.summary(user_id, leave_type_id, as_of = nil)
    scope = for_pair(user_id, leave_type_id)
    scope = scope.where('entry_date <= ?', as_of) if as_of.present?
    rows = scope.to_a
    entitled = rows.select { |r| r.entry_type == 'entitlement' }.sum { |r| r.days.to_f }
    taken = rows.select { |r| r.entry_type == 'taken' }.sum { |r| r.days.to_f }
    adjusted = rows.select { |r| %w[adjustment opening].include?(r.entry_type) }.sum { |r| r.days.to_f }
    carried = rows.select { |r| r.entry_type == 'carry_over' }.sum { |r| r.days.to_f }
    {
      :entitled => entitled,
      :used => taken.abs,
      :adjusted => adjusted,
      :carried => carried,
      :balance => entitled + taken + adjusted + carried,
      :policy => (WkLeavePolicy.active_on(as_of || Date.current).ordered.where(:leave_type_id => [nil, leave_type_id]).first rescue nil)
    }
  end

  def type_label
    case entry_type
    when 'entitlement' then 'Annual entitlement'
    when 'taken' then 'Leave taken'
    when 'adjustment' then 'Adjustment'
    when 'opening' then 'Opening balance'
    when 'carry_over' then 'Carried over'
    else entry_type.to_s
    end
  end
end
