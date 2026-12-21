class WkPayrollCalculator
  # Payroll engine: builds the payslip lines of every employee the run covers
  # and rolls them up into the payslip and run totals.
  #
  # Assumptions recorded for this build (decision A for each open item):
  #   * what is paid comes from the payroll rule pack of the employee's payroll
  #     group, falling back to the lines of the employee's compensation structure;
  #   * unpaid leave (leave type with is_paid = false) is deducted at
  #     base / working days of the period per unpaid day;
  #   * country tax is a flat rate with an allowance from wk_payslip_countries,
  #     resolved through the payroll group country code.
  Result = Struct.new(:payslip, :lines, :gross, :deductions, :net, :errors, keyword_init: true)

  # Returns the number of payslips calculated.
  def self.calculate_run(run)
    period = run.period
    return 0 if period.nil?
    calculated = 0
    User.active.order(:firstname, :lastname).each do |user|
      assignment = assignment_for(user, period)
      next if assignment.nil?
      payslip = WkPayslip.find_or_initialize_by(:user_id => user.id, :period_name => period.name)
      payslip.payroll_run_id = run.id
      payslip.status = 'draft' if payslip.new_record?
      payslip.issued_on ||= nil
      payslip.save
      calculate_payslip(payslip, period, assignment)
      calculated += 1
    end
    run.update(:employee_count => run.payslips.count,
               :total_gross => run.payslips.sum(:gross), :total_net => run.payslips.sum(:net))
    calculated
  end

  # An assignment covers the period when it is in force at some point of it.
  def self.assignment_for(user, period)
    WkPayrollAssignment.where(:user_id => user.id).order(:effective_from => :desc, :id => :desc).to_a.detect do |a|
      (a.effective_from.nil? || a.effective_from <= period.ends_on) &&
        (a.effective_to.nil? || a.effective_to >= period.starts_on)
    end
  end

  def self.calculate_payslip(payslip, period, assignment = nil)
    user = payslip.user
    assignment ||= assignment_for(user, period)
    base, currency = base_amount_for(user, period, assignment)
    fte = WkUser.where(:user_id => user.id).pluck(:fte).first.to_f
    fte = 1.0 if fte <= 0

    lines = []
    gross = 0.0
    # A rule pack lists what is paid on top of the base; a compensation structure
    # lists the whole package (its own basic earning included), so the synthetic
    # base line is only added for the rule pack path. The base is still the
    # reference for percent components and the unpaid-leave day rate.
    if WkPayrollRulePack.for_group_on(assignment&.payroll_group_id, period.ends_on).present?
      gross = base
      lines << build_line(payslip, nil, 'BASE', 'Base amount', 'earning', 'base', base, 'component', 0, nil)
    end
    inputs = { 'base' => base }
    deductions = 0.0

    component_lines(payslip, user, period, assignment, base, fte).each_with_index do |entry, index|
      component = entry[:component]
      amount = component.amount_for(base, inputs, gross, fte)
      next if amount.nil?
      inputs[component.code.to_s] = amount
      if component.kind == 'deduction'
        deductions += amount
      else
        gross += amount
      end
      lines << build_line(payslip, component, component.code.to_s, component.name.to_s, component.kind.to_s,
                          component.calculation.to_s, amount, 'component', index + 1, entry[:note])
    end

    unpaid_days, unpaid_amount = unpaid_leave_for(user, period, base)
    if unpaid_amount > 0
      deductions += unpaid_amount
      lines << build_line(payslip, nil, 'UNPAID', I18n.t(:label_wk_payslip_unpaid_leave), 'deduction', 'days',
                          unpaid_amount, 'unpaid_leave', 900, I18n.t(:label_wk_payslip_unpaid_leave_note, :days => unpaid_days))
    end

    tax_code, tax_amount = country_tax_for(assignment, gross, currency)
    if tax_amount > 0
      deductions += tax_amount
      lines << build_line(payslip, nil, 'TAX', I18n.t(:label_wk_payslip_country_tax), 'deduction', 'percent',
                          tax_amount, 'tax', 950, tax_code.to_s)
    end

    # Manual lines added by payroll keep their place: only the calculated lines
    # are replaced, then the payslip totals are rebuilt from every line.
    payslip.lines.where(:source => %w[component unpaid_leave tax]).delete_all
    lines.each(&:save!)
    payslip.update(:currency => currency, :calculated_at => Time.current)
    payslip.recalculate_totals!
    Result.new(:payslip => payslip, :lines => payslip.lines.ordered.to_a, :gross => payslip.gross.to_f,
               :deductions => payslip.deductions.to_f, :net => payslip.net.to_f, :errors => [])
  end

  # Recalculates a payslip without keeping the result, for the checks that
  # compare a stored payslip with what today's data would produce.
  def self.preview(payslip, period, assignment = nil)
    result = nil
    ActiveRecord::Base.transaction do
      result = calculate_payslip(payslip, period, assignment)
      raise ActiveRecord::Rollback
    end
    result
  end

  # Base pay: the employee's compensation revision in force, else the latest
  # basic-pay salary row.
  def self.base_amount_for(user, period, assignment)
    revision = WkCompensationRevision.where(:employee_id => user.id, :status => %w[approved applied])
                                     .where('effective_from <= ?', period.ends_on)
                                     .order(:effective_from => :desc, :id => :desc).first
    if revision.present?
      return [revision.base_amount.to_f, revision.currency.presence || currency_for(assignment)]
    end
    basic = WkSalary.joins('INNER JOIN wk_salary_components sc ON sc.id = wk_salaries.salary_component_id')
                    .where(:user_id => user.id, 'sc.component_type' => 'b')
                    .where('salary_date <= ?', period.ends_on)
                    .order(:salary_date => :desc, :id => :desc).first
    return [basic.amount.to_f, basic.currency.presence || currency_for(assignment)] if basic.present?
    [0.0, currency_for(assignment)]
  end

  def self.currency_for(assignment)
    group = assignment.present? && assignment.payroll_group_id.present? ? WkPayrollGroup.find_by(:id => assignment.payroll_group_id) : nil
    return group.currency if group.respond_to?(:currency) && group.currency.present?
    pack = WkPayrollRulePack.for_group_on(assignment&.payroll_group_id, Date.current)
    pack.present? && pack.currency.present? ? pack.currency : 'EUR'
  end

  # Components to pay: the rule pack lines of the payroll group, else the lines
  # of the structure the employee revision points at.
  def self.component_lines(payslip, user, period, assignment, base, fte)
    pack = WkPayrollRulePack.for_group_on(assignment&.payroll_group_id, period.ends_on)
    result = []
    if pack.present?
      pack.lines.each do |line|
        next if line.use == 'no'
        component = line.component
        next if component.nil?
        component = component.dup
        component.percent = line.override_percent if line.override_percent.present?
        result << { :component => component, :note => pack.name }
      end
    else
      revision = WkCompensationRevision.where(:employee_id => user.id, :status => %w[approved applied])
                                       .where('effective_from <= ?', period.ends_on)
                                       .order(:effective_from => :desc, :id => :desc).first
      return [] if revision.nil? || revision.structure_id.blank?
      WkCompensationStructureLine.where(:structure_id => revision.structure_id).order(:sort_order, :id).each do |line|
        next if line.use == 'no' || line.component.nil?
        result << { :component => line.component, :note => revision.structure&.name }
      end
    end
    result
  end

  # Unpaid days in the period (leave types with is_paid = false) and their
  # amount at base / working days of the period.
  def self.unpaid_leave_for(user, period, base)
    unpaid_type_ids = WkLeaveTypeSetting.where(:is_paid => false).pluck(:issue_id)
    return [0.0, 0.0] if unpaid_type_ids.empty? || base <= 0
    working_days = (period.starts_on..period.ends_on).count { |d| WkLeaveRule.working_date?(user.id, d) }
    return [0.0, 0.0] if working_days.zero?
    day_rate = base / working_days
    days = 0.0
    WkLeaveReq.get_all.where(:user_id => user.id, :leave_type_id => unpaid_type_ids, :wk_statuses => { :status => 'A' })
               .where('wk_leave_reqs.start_date <= ? AND wk_leave_reqs.end_date >= ?', period.ends_on, period.starts_on)
               .to_a.each do |request|
      if request.respond_to?(:half_day) && request.half_day.present?
        days += 0.5
        next
      end
      from = request.start_date.to_date < period.starts_on ? period.starts_on : request.start_date.to_date
      to = request.end_date.to_date > period.ends_on ? period.ends_on : request.end_date.to_date
      days += (from..to).count { |d| WkLeaveRule.working_date?(user.id, d) }
    end
    [days, (days * day_rate).round(2)]
  end

  # Flat country tax with an allowance from wk_payslip_countries, resolved by
  # the payroll group country code.
  def self.country_tax_for(assignment, gross, currency)
    group = assignment.present? && assignment.payroll_group_id.present? ? WkPayrollGroup.find_by(:id => assignment.payroll_group_id) : nil
    code = group.present? && group.try(:country_code).present? ? group.country_code.to_s : nil
    return [nil, 0.0] if code.blank? || gross <= 0
    country = WkPayslipCountry.where(:active => true).detect { |c| c.code.to_s.strip.downcase == code.strip.downcase }
    return [code, 0.0] if country.nil?
    amount = country.tax_for(gross)
    return [code, 0.0] if amount <= 0
    [code, amount]
  end

  def self.build_line(payslip, component, code, name, kind, basis, amount, source, sort_order, note)
    WkPayslipLine.new(:payslip_id => payslip.id, :component_id => component&.id, :code => code.to_s, :name => name.to_s,
                      :kind => kind.to_s, :basis => basis.to_s, :amount => amount.to_f.round(2),
                      :source => source, :sort_order => sort_order, :note => note)
  end
end
