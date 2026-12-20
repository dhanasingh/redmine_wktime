class WkLeaveAccrualGenerator
  def initialize(year)
    @year = year.to_i
    @year = Date.current.year if @year < 1900 || @year > 2200
  end

  attr_reader :year

  def run
    created_ledger = 0
    updated_balances = 0
    policies = WkLeavePolicy.active_on(Date.new(@year, 1, 1)).ordered.where.not(:leave_type_id => nil).to_a
    policies.each do |policy|
      leave_type_id = policy.leave_type_id
      User.active.order(:id).find_each do |user|
        next unless eligible?(policy, user)
        entitled = entitlement_for(policy, user)
        carried = carried_over(policy, user, leave_type_id)
        taken = taken_days(user.id, leave_type_id)

        created_ledger += sync_ledger(user.id, leave_type_id, entitled, carried)
        updated_balances += sync_balance(user.id, leave_type_id, carried + entitled, taken)
      end
    end
    { :ledger_entries => created_ledger, :balances => updated_balances }
  end

  def eligible?(policy, user)
    wk_user = WkUser.find_by(:user_id => user.id)
    return false if wk_user.nil?
    types = policy.employment_type_list
    return false if types.any? && !types.include?(wk_user.employment_type)
    locations = policy.location_id_list
    return false if locations.any? && !locations.include?(wk_user.location_id)
    departments = policy.department_id_list
    return false if departments.any? && !departments.include?(wk_user.department_id)
    if policy.min_service_days.to_i > 0 && wk_user.join_date.present?
      return false if (Date.new(@year, 1, 1) - wk_user.join_date.to_date).to_i < policy.min_service_days.to_i
    end
    true
  end

  def entitlement_for(policy, user)
    base = policy.entitlement_days.to_f
    return 0.0 if base <= 0
    case policy.accrual_method
    when 'monthly'
      (base * months_of_service(policy, user) / 12.0).round(2)
    when 'none'
      0.0
    else
      base
    end
  end

  def months_of_service(policy, user)
    wk_user = WkUser.find_by(:user_id => user.id)
    start = wk_user&.join_date.present? ? wk_user.join_date.to_date : Date.new(@year, 1, 1)
    effective = [Date.new(@year, 1, 1), start].max
    finish = Date.new(@year, 12, 31)
    return 12 if effective <= Date.new(@year, 1, 1)
    months = (finish.year * 12 + finish.month) - (effective.year * 12 + effective.month) + 1
    months.clamp(0, 12)
  end

  def carried_over(policy, user, leave_type_id)
    return 0.0 if policy.carry_forward_max.to_f <= 0
    previous = WkUserLeave.where(:user_id => user.id, :issue_id => leave_type_id)
                          .where('accrual_on < ?', Date.new(@year, 1, 1)).order(:accrual_on => :desc).first
    return 0.0 if previous.nil?
    closing = previous.balance.to_f + previous.accrual.to_f - previous.used.to_f
    return 0.0 if closing <= 0
    [closing, policy.carry_forward_max.to_f].min.round(2)
  end

  def taken_days(user_id, leave_type_id)
    requests = WkLeaveReq.get_all.where(:user_id => user_id, :leave_type_id => leave_type_id, :wk_statuses => { :status => 'A' })
                            .where('wk_leave_reqs.start_date >= ? AND wk_leave_reqs.start_date <= ?',
                                   Date.new(@year, 1, 1), Date.new(@year, 12, 31)).to_a
    requests.sum do |r|
      WkLeaveRule.request_days(r)
    end
  end

  def sync_ledger(user_id, leave_type_id, entitled, carried)
    written = 0
    if entitled > 0
      written += 1 unless WkLeaveLedgerEntry.exists?(:user_id => user_id, :leave_type_id => leave_type_id,
                                                      :entry_date => Date.new(@year, 1, 1), :entry_type => 'entitlement')
      unless WkLeaveLedgerEntry.exists?(:user_id => user_id, :leave_type_id => leave_type_id,
                                        :entry_date => Date.new(@year, 1, 1), :entry_type => 'entitlement')
        WkLeaveLedgerEntry.create!(:user_id => user_id, :leave_type_id => leave_type_id,
                                   :entry_date => Date.new(@year, 1, 1), :entry_type => 'entitlement',
                                   :days => entitled, :note => "Entitlement #{@year}")
      end
    end
    if carried > 0
      unless WkLeaveLedgerEntry.exists?(:user_id => user_id, :leave_type_id => leave_type_id,
                                        :entry_date => Date.new(@year, 1, 1), :entry_type => 'carry_over')
        WkLeaveLedgerEntry.create!(:user_id => user_id, :leave_type_id => leave_type_id,
                                   :entry_date => Date.new(@year, 1, 1), :entry_type => 'carry_over',
                                   :days => carried, :note => "Carried over from #{@year - 1}")
        written += 1
      end
    end
    written
  end

  def sync_balance(user_id, leave_type_id, balance, used)
    row = WkUserLeave.find_or_initialize_by(:user_id => user_id, :issue_id => leave_type_id,
                                            :accrual_on => Date.new(@year, 1, 1))
    row.balance = balance.round(2)
    row.accrual = 0
    row.used = used.to_f.round(2)
    row.new_record? || row.changed? ? (row.save! ? 1 : 0) : 0
  end
end
