class WkExpenseReport < ApplicationRecord
  STATUSES = %w[draft submitted approved rejected paid].freeze
  belongs_to :user
  has_many :advances, :class_name => 'WkExpenseAdvance', :foreign_key => 'user_id', :primary_key => 'user_id'
  validates_presence_of :user_id, :title
  validates_inclusion_of :status, :in => STATUSES
  scope :recent, -> { order(:id => :desc) }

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
