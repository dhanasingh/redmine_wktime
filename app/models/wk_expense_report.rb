class WkExpenseReport < ApplicationRecord
  STATUSES = %w[draft submitted approved rejected paid partially_paid cancelled].freeze
  belongs_to :user
  has_many :advances, :class_name => 'WkExpenseAdvance', :foreign_key => 'user_id', :primary_key => 'user_id'
  has_many :payments, -> { order(:paid_on => :desc, :id => :desc) }, :class_name => 'WkExpensePayment', :foreign_key => 'report_id', :dependent => :destroy
  validates_presence_of :user_id, :title
  validates_inclusion_of :status, :in => STATUSES
  scope :recent, -> { order(:id => :desc) }

  # Money still owed to the employee on this claim.
  def outstanding_now
    total.to_f - paid_total.to_f
  end

  # Records a reimbursement: the payment row, then the claim totals and status.
  # An idempotency key already used returns the earlier payment and records
  # nothing, so a double submit cannot pay a claim twice.
  def record_payment!(attrs, by_user, idempotency_key = nil)
    key = idempotency_key.to_s.strip.presence
    if key.present?
      existing = WkExpensePayment.find_by(:idempotency_key => key)
      return [existing, false] if existing.present?
    end
    payment = WkExpensePayment.new(:report_id => id, :amount => attrs[:amount], :paid_on => attrs[:paid_on].presence || Date.current,
                                   :payment_method => attrs[:payment_method].presence, :reference => attrs[:reference].to_s.strip.presence,
                                   :idempotency_key => key, :created_by_user_id => by_user&.id)
    return [payment, false] unless payment.save
    paid = paid_total.to_f + payment.amount.to_f
    remaining = total.to_f - paid
    update(:paid_total => paid.round(2), :outstanding => remaining.round(2),
           :status => remaining <= 0 ? 'paid' : 'partially_paid')
    [payment, true]
  end

  # Cancels an unpaid claim: the reason is kept with the cancellation.
  def cancel!(reason, by_user)
    update(:status => 'cancelled', :cancel_reason => reason.to_s.strip.presence, :cancelled_at => Time.current)
  end

  # Claims of the same employee sharing a title, when an active policy blocks
  # duplicate claims. These are the claims a policy reviewer has to look at.
  def self.duplicate_findings
    return [] unless WkExpensePolicy.active.where(:block_duplicates => true).exists?
    groups = all.to_a.group_by { |r| [r.user_id, r.title.to_s.strip.downcase] }
    groups.values.select { |list| list.size > 1 }.flatten.sort_by { |r| [r.user_id.to_i, r.id.to_i] }
  end

  # Approved and paid claim totals per department for one calendar year.
  def self.approved_spend_by_department(year)
    reports = where(:status => %w[approved paid]).to_a.select { |r| r.created_at.present? && r.created_at.year == year.to_i }
    employees = WkUser.all.index_by(&:user_id)
    departments = WkCrmEnumeration.where(:enum_type => 'DP').pluck(:id, :name).to_h
    totals = Hash.new(0.0)
    reports.each do |report|
      department_id = employees[report.user_id]&.department_id
      name = departments[department_id].to_s
      totals[name] += report.total.to_f
    end
    totals.map { |name, amount| { :department => name, :amount => amount.round(2) } }
          .sort_by { |row| [-row[:amount], row[:department]] }
  end
end
