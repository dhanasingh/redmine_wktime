class WkPayrollPeriod < ApplicationRecord
  STATUSES = %w[open locked closed exported].freeze
  has_many :runs, :class_name => 'WkPayrollRun', :foreign_key => 'period_id', :dependent => :destroy
  validates_presence_of :name, :starts_on, :ends_on
  validates_inclusion_of :status, :in => STATUSES

  # Leave approved after a period was locked that falls inside it. Late changes
  # are added as corrections to the next period that is locked.
  def self.late_changes
    locked = where(:status => 'closed').order(:starts_on).to_a
    return [] if locked.empty?
    approved = WkLeaveReq.get_all.where(:wk_statuses => { :status => 'A' }).to_a
    rows = []
    locked.each do |period|
      approved.each do |request|
        next unless request.start_date.to_date <= period.ends_on && request.end_date.to_date >= period.starts_on
        next unless request.updated_at.present? && request.updated_at.to_date > period.ends_on
        rows << { :period => period, :leave => request }
      end
    end
    rows
  end
end
