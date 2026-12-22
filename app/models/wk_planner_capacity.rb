class WkPlannerCapacity
  # Workload maths behind the Resource Planner screens (calendar grid, capacity
  # planning, forecast, balancing, dashboards).
  #
  # Bookings come from five sources so nothing is stored twice:
  #   * wk_resource_bookings   - manual items (meeting, support, issue, training, other)
  #   * wk_leave_reqs          - approved leave (type leave)
  #   * wk_public_holidays     - holidays (type holiday)
  #   * wk_training_sessions   - training sessions the employee is attending
  #   * wk_workforce_allocations - project allocations (type allocation)
  #
  # Day capacity is the employee working calendar hours_per_day (default 8) times
  # the employee FTE, zero on non-working days and public holidays.
  Entries = Struct.new(:key, :item_type, :title, :user_id, :project_id, :issue_id, :start_at, :end_at,
                       :source, :reference_id, :extra, keyword_init: true)

  ITEM_TYPES = %w[issue meeting leave training holiday support allocation].freeze
  MANUAL_TYPES = WkResourceBooking::ITEM_TYPES

  # Upper bound of each workload band, in percent of capacity.
  BAND_BOUNDS = [
    ['free', 25.0],
    ['light', 50.0],
    ['busy', 80.0],
    ['full', 100.0]
  ].freeze

  class << self
    def reset_cache!
      @calendar_cache = nil
      @fte_cache = nil
      @capacity_cache = nil
      @holiday_cache = nil
      @user_name_cache = nil
    end

    # ---------- calendar / capacity ----------

    def calendar_for(user_id, date)
      @calendar_cache ||= {}
      key = "#{user_id}:#{date.to_date}"
      return @calendar_cache[key] if @calendar_cache.key?(key)
      assigned = WkEmployeeWorkCalendar.for_user_on(user_id, date)
      calendar = assigned.present? ? assigned.leave_calendar : nil
      if calendar.nil?
        wk_user = WkUser.find_by(:user_id => user_id)
        if wk_user.present? && wk_user.location_id.present?
          calendar = WkLeaveCalendar.where(:active => true).detect { |c| c.location_id_list.include?(wk_user.location_id) }
        end
      end
      calendar ||= WkLeaveCalendar.where(:active => true).order(:id).first
      @calendar_cache[key] = calendar
    end

    def hours_per_day(user_id, date)
      calendar = calendar_for(user_id, date)
      hours = calendar.present? ? calendar.hours_per_day.to_f : 0.0
      hours = 8.0 if hours <= 0
      hours
    end

    def fte_for(user_id)
      @fte_cache ||= {}
      return @fte_cache[user_id] if @fte_cache.key?(user_id)
      fte = WkUser.where(:user_id => user_id).pluck(:fte).first.to_f
      @fte_cache[user_id] = fte <= 0 ? 1.0 : fte
    end

    # Hours available to an employee on a date.
    def day_capacity(user_id, date)
      date = date.to_date
      @capacity_cache ||= {}
      key = "#{user_id}:#{date}"
      return @capacity_cache[key] if @capacity_cache.key?(key)
      value =
        if WkLeaveRule.working_date?(user_id, date)
          (hours_per_day(user_id, date) * fte_for(user_id)).round(2)
        else
          0.0
        end
      @capacity_cache[key] = value
    end

    # ---------- entries ----------

    # All bookings for the range, filtered by user scope and the optional
    # filters: :user_id, :user_ids, :group_id, :project_id, :item_type, :q.
    def entries(from, to, filters = {})
      from = from.to_date
      to = to.to_date
      filters = (filters || {}).symbolize_keys
      user_ids = scope_user_ids(filters)
      return [] if user_ids.empty?

      list = []
      list.concat(manual_entries(from, to, user_ids))
      list.concat(leave_entries(from, to, user_ids)) if type_wanted?(filters, 'leave')
      list.concat(holiday_entries(from, to, user_ids)) if type_wanted?(filters, 'holiday')
      list.concat(training_entries(from, to, user_ids)) if type_wanted?(filters, 'training')
      list.concat(allocation_entries(from, to, user_ids)) if type_wanted?(filters, 'allocation')
      filter_entries(list, filters)
    end

    def scope_user_ids(filters)
      ids = User.active.pluck(:id)
      if filters[:user_id].present?
        ids &= [filters[:user_id].to_i]
      elsif filters[:user_ids].present?
        ids &= Array(filters[:user_ids]).map(&:to_i)
      end
      if filters[:group_id].present?
        group = Group.find_by(:id => filters[:group_id].to_i)
        ids &= group.present? ? group.users.pluck(:id) : []
      end
      ids
    end

    def type_wanted?(filters, type)
      filters[:item_type].blank? || filters[:item_type].to_s == 'all' || filters[:item_type].to_s == type
    end

    def filter_entries(list, filters)
      list = list.select { |e| e.project_id.to_i == filters[:project_id].to_i } if filters[:project_id].present?
      if filters[:item_type].present? && filters[:item_type].to_s != 'all'
        list = list.select { |e| e.item_type == filters[:item_type].to_s }
      end
      if filters[:q].present?
        needle = filters[:q].to_s.downcase
        list = list.select { |e| e.title.to_s.downcase.include?(needle) }
      end
      list.sort_by { |e| [e.start_at, e.user_id.to_i, e.title.to_s] }
    end

    def manual_entries(from, to, user_ids)
      WkResourceBooking.between(from, to).where(:user_id => user_ids).to_a.map do |b|
        Entries.new(:key => "booking:#{b.id}", :item_type => b.item_type, :title => b.title, :user_id => b.user_id,
                    :project_id => b.project_id, :issue_id => b.issue_id, :start_at => b.start_at, :end_at => b.end_at,
                    :source => 'booking', :reference_id => b.id, :extra => {})
      end
    end

    def leave_entries(from, to, user_ids)
      requests = WkLeaveReq.get_all.where(:user_id => user_ids, :wk_statuses => { :status => 'A' })
                              .where('wk_leave_reqs.start_date <= ? AND wk_leave_reqs.end_date >= ?',
                                     to.end_of_day, from.beginning_of_day).to_a
      return [] if requests.empty?
      titles = Issue.where(:id => requests.map(&:leave_type_id).uniq).pluck(:id, :subject).to_h
      requests.map do |r|
        Entries.new(:key => "leave:#{r.id}", :item_type => 'leave', :title => titles[r.leave_type_id].to_s,
                    :user_id => r.user_id, :project_id => nil, :issue_id => nil,
                    :start_at => r.start_date.to_date.beginning_of_day, :end_at => r.end_date.to_date.end_of_day,
                    :source => 'leave', :reference_id => r.id, :extra => { :half_day => r.half_day.present? })
      end
    end

    def holiday_entries(from, to, user_ids)
      descriptions = WkPublicHoliday.where(:holiday_date => from..to).order(:id).to_a
      return [] if descriptions.empty?
      list = []
      user_ids.each do |user_id|
        WkLeaveRule.public_holiday_dates(user_id, from, to).each do |date|
          holiday = descriptions.detect { |h| h.holiday_date.to_date == date }
          list << Entries.new(:key => "holiday:#{user_id}:#{date}", :item_type => 'holiday',
                              :title => holiday.present? ? holiday.description.to_s : '',
                              :user_id => user_id, :project_id => nil, :issue_id => nil,
                              :start_at => date.beginning_of_day, :end_at => date.end_of_day,
                              :source => 'holiday', :reference_id => holiday&.id, :extra => {})
        end
      end
      list
    end

    def training_entries(from, to, user_ids)
      sessions = WkTrainingSession.where('starts_at <= ? AND ends_at >= ?', to.end_of_day, from.beginning_of_day).to_a
      return [] if sessions.empty?
      attendees = WkTrainingSessionAttendee.where(:session_id => sessions.map(&:id), :user_id => user_ids)
                                           .where.not(:status => 'cancelled').to_a
      return [] if attendees.empty?
      session_by_id = sessions.index_by(&:id)
      course_names = WkTraining.where(:id => sessions.map(&:training_id).uniq).pluck(:id, :name).to_h
      attendees.map do |a|
        session_row = session_by_id[a.session_id]
        next nil if session_row.nil?
        Entries.new(:key => "training:#{a.id}", :item_type => 'training',
                    :title => course_names[session_row.training_id].to_s, :user_id => a.user_id,
                    :project_id => nil, :issue_id => nil, :start_at => session_row.starts_at,
                    :end_at => session_row.ends_at || session_row.starts_at,
                    :source => 'training', :reference_id => a.id, :extra => {})
      end.compact
    end

    def allocation_entries(from, to, user_ids)
      allocations = WkWorkforceAllocation.where(:employee_id => user_ids).to_a.select do |a|
        a.start_on <= to && (a.end_on.nil? || a.end_on >= from)
      end
      return [] if allocations.empty?
      project_names = Project.where(:id => allocations.map(&:project_id).uniq).pluck(:id, :name).to_h
      allocations.map do |a|
        title = project_names[a.project_id].to_s
        title = [title, a.role_name].reject(&:blank?).join(' - ')
        Entries.new(:key => "allocation:#{a.id}", :item_type => 'allocation', :title => title,
                    :user_id => a.employee_id, :project_id => a.project_id, :issue_id => nil,
                    :start_at => a.start_on.to_date.beginning_of_day,
                    :end_at => (a.end_on || [to, a.start_on].max).to_date.end_of_day,
                    :source => 'allocation', :reference_id => a.id,
                    :extra => { :mode => a.allocation_mode, :percent => a.allocation_percent.to_f,
                                :hours => a.allocated_hours.to_f })
      end
    end

    # ---------- hours ----------

    # Hours an entry books on a date: zero unless the date is inside the entry.
    def hours_on(entry, date)
      date = date.to_date
      return 0.0 if entry.start_at.blank? || entry.end_at.blank?
      return 0.0 if date < entry.start_at.to_date || date > entry.end_at.to_date
      case entry.item_type
      when 'holiday'
        0.0
      when 'leave'
        capacity = day_capacity(entry.user_id, date)
        entry.extra[:half_day] ? (capacity * 0.5).round(2) : capacity
      when 'allocation'
        return 0.0 unless WkLeaveRule.working_date?(entry.user_id, date)
        if entry.extra[:mode].to_s == 'hours'
          working_days = working_days_between(entry.user_id, entry.start_at.to_date, entry.end_at.to_date)
          return 0.0 if working_days.zero?
          (entry.extra[:hours].to_f / working_days).round(2)
        else
          (day_capacity(entry.user_id, date) * entry.extra[:percent].to_f / 100.0).round(2)
        end
      else
        hours_overlapping(entry, date)
      end
    end

    def hours_overlapping(entry, date)
      return 0.0 if entry.start_at.blank? || entry.end_at.blank?
      day_from = date.to_date.beginning_of_day
      day_to = date.to_date.end_of_day
      from = entry.start_at > day_from ? entry.start_at : day_from
      to = entry.end_at < day_to ? entry.end_at : day_to
      return 0.0 if to <= from
      ((to - from) / 3600.0).round(2)
    end

    def working_days_between(user_id, from, to)
      (from..to).count { |d| WkLeaveRule.working_date?(user_id, d) }
    end

    def booked_hours(user_id, date, list = nil)
      date = date.to_date
      list ||= entries(date, date, :user_id => user_id)
      list.select { |e| e.user_id == user_id }.sum { |e| hours_on(e, date) }.round(2)
    end

    # ---------- bands ----------

    def band(pct)
      return 'off' if pct.nil?
      BAND_BOUNDS.each do |name, bound|
        return name if pct <= bound
      end
      'overbooked'
    end

    def band_for(user_id, date, list = nil)
      capacity = day_capacity(user_id, date)
      return 'off' if capacity <= 0
      band(booked_hours(user_id, date, list) / capacity * 100.0)
    end

    # ---------- capacity planning ----------

    def capacity_row(user_id, from, to, list = nil, daily = nil)
      from = from.to_date
      to = to.to_date
      list ||= entries(from, to, :user_id => user_id) if daily.nil?
      mine = daily.present? ? nil : list.select { |e| e.user_id == user_id }
      bucket = daily.present? ? (daily[user_id] || {}) : nil
      available = 0.0
      planned = 0.0
      overtime = 0.0
      idle = 0.0
      shortage_days = 0
      (from..to).each do |date|
        capacity = day_capacity(user_id, date)
        next if capacity <= 0
        booked = bucket.nil? ? mine.sum { |e| hours_on(e, date) } : (bucket[date] || 0.0)
        available += capacity
        planned += booked
        overtime += booked - capacity if booked > capacity
        idle += capacity - booked if booked < capacity
        shortage_days += 1 if booked > capacity + 0.001
      end
      utilization = available.zero? ? 0.0 : (planned / available * 100.0).round(1)
      { :user_id => user_id, :available => available.round(2), :planned => planned.round(2),
        :remaining => (available - planned).round(2), :utilization => utilization,
        :overtime => overtime.round(2), :idle => idle.round(2), :shortage_days => shortage_days }
    end

    # The KPI totals shown above the capacity table.
    def summary(from, to, filters = {})
      from = from.to_date
      to = to.to_date
      list = entries(from, to, filters)
      users = scope_user_ids(filters)
      daily = daily_hours(list, from, to)
      rows = users.map { |id| capacity_row(id, from, to, list, daily) }
      available = rows.sum { |r| r[:available] }.round(2)
      planned = rows.sum { |r| r[:planned] }.round(2)
      { :users => rows.size, :available => available, :planned => planned,
        :remaining => (available - planned).round(2),
        :utilization => available.zero? ? 0.0 : (planned / available * 100.0).round(1),
        :overtime => rows.sum { |r| r[:overtime] }.round(2),
        :idle => rows.sum { |r| r[:idle] }.round(2),
        :shortage_days => rows.sum { |r| r[:shortage_days] },
        :rows => rows }
    end

    # The 30 / 60 / 90 / 180 day forecast cards.
    def interval_summary(from, days, filters = {})
      from = from.to_date
      to = from + days.to_i - 1
      totals = summary(from, to, filters)
      { :days => days.to_i, :from => from, :to => to, :available => totals[:available],
        :planned => totals[:planned], :utilization => totals[:utilization],
        :shortage_days => totals[:shortage_days] }
    end

    # Per-user utilisation for each month of the forecast table.
    def monthly_percent(months, filters = {})
      user_ids = scope_user_ids(filters)
      result = {}
      user_ids.each { |id| result[id] = [] }
      months.each do |year, month|
        from = Date.new(year.to_i, month.to_i, 1)
        to = from.end_of_month
        list = entries(from, to, filters)
        user_ids.each do |id|
          row = capacity_row(id, from, to, list)
          result[id] << { :year => year.to_i, :month => month.to_i, :label => from.strftime('%b %Y'),
                          :utilization => row[:utilization], :available => row[:available],
                          :planned => row[:planned] }
        end
      end
      result
    end

    # ---------- balancing ----------

    # Advisory suggestions to relieve overbooked people: move a booking to a
    # colleague with room on that day, or delay it to the next free day of the
    # same employee. Nothing is written.
    def balancing_suggestions(from, to, filters = {})
      from = from.to_date
      to = to.to_date
      user_ids = scope_user_ids(filters)
      list = entries(from, to, filters)
      rows = user_ids.map { |id| [id, capacity_row(id, from, to, list)] }.to_h
      suggestions = []
      rows.each do |user_id, row|
        next if row[:utilization] <= 100.0
        (from..to).each do |date|
          capacity = day_capacity(user_id, date)
          next if capacity <= 0
          mine = list.select { |e| e.user_id == user_id }
          booked = mine.sum { |e| hours_on(e, date) }
          next if booked <= capacity + 0.001
          candidates = mine.select { |e| %w[meeting support issue training other allocation].include?(e.item_type) }
                           .map { |e| [e, hours_on(e, date)] }
                           .select { |_, hours| hours > 0 }
                           .sort_by { |_, hours| -hours }
          entry, hours = candidates.first
          next if entry.nil?
          target_user = reassign_target(user_id, date, hours, list, user_ids)
          if target_user.present?
            suggestions << { :kind => 'reassign', :date => date, :user_id => user_id, :to_user_id => target_user,
                             :hours => hours, :title => entry.title, :entry_key => entry.key,
                             :booking_id => (entry.source == 'booking' ? entry.reference_id : nil) }
          else
            new_date = next_free_date(user_id, date, hours, list, to + 60)
            next if new_date.nil?
            suggestions << { :kind => 'delay', :date => date, :user_id => user_id, :to_date => new_date,
                             :hours => hours, :title => entry.title, :entry_key => entry.key,
                             :booking_id => (entry.source == 'booking' ? entry.reference_id : nil) }
          end
          break if suggestions.size >= 100
        end
      end
      suggestions.sort_by { |s| [s[:date], s[:user_id].to_i] }
    end

    def reassign_target(user_id, date, hours, list, user_ids)
      capacity_cache = {}
      user_ids.each do |other_id|
        next if other_id == user_id
        capacity = day_capacity(other_id, date)
        next if capacity <= 0
        busy = list.select { |e| e.user_id == other_id }.sum { |e| hours_on(e, date) }
        free = capacity - busy
        capacity_cache[other_id] = free if free >= hours
      end
      capacity_cache.max_by { |_, free| free }&.first
    end

    def next_free_date(user_id, date, hours, list, last_date)
      (date + 1).upto(last_date) do |candidate|
        capacity = day_capacity(user_id, candidate)
        next if capacity <= 0
        busy = list.select { |e| e.user_id == user_id }.sum { |e| hours_on(e, candidate) }
        return candidate if capacity - busy >= hours
      end
      nil
    end

    # ---------- dashboards ----------

    # Yields each date the entry covers inside the range together with its hours
    # on that day, so the dashboard widgets scan an entry once instead of once
    # per employee and day.
    def each_daily_hours(entry, from, to)
      return if entry.start_at.blank? || entry.end_at.blank?
      first = entry.start_at.to_date
      first = from if first < from
      last = entry.end_at.to_date
      last = to if last > to
      return if last < first
      (first..last).each do |date|
        hours = hours_on(entry, date)
        next if hours.zero?
        yield date, hours
      end
    end

    # Booked hours per employee per date for the entries in the range.
    def daily_hours(list, from, to)
      from = from.to_date
      to = to.to_date
      totals = {}
      Array(list).each do |entry|
        bucket = (totals[entry.user_id] ||= {})
        each_daily_hours(entry, from, to) { |date, hours| bucket[date] = (bucket[date] || 0.0) + hours }
      end
      totals
    end

    # Hours per project for every dated entry in the range, biggest first.
    def project_allocation(from, to, filters = {})
      from = from.to_date
      to = to.to_date
      list = entries(from, to, filters).select { |e| e.project_id.present? }
      return [] if list.empty?
      names = Project.where(:id => list.map(&:project_id).uniq).pluck(:id, :name).to_h
      totals = Hash.new(0.0)
      list.each { |entry| each_daily_hours(entry, from, to) { |_date, value| totals[entry.project_id] += value } }
      totals.map { |project_id, hours| { :project_id => project_id, :name => names[project_id].to_s, :hours => hours.round(2) } }
            .sort_by { |row| [-row[:hours], row[:name]] }
    end

    # Utilisation of each calendar week (Monday to Sunday) clipped to the range.
    def weekly_trend(from, to, filters = {})
      from = from.to_date
      to = to.to_date
      user_ids = scope_user_ids(filters)
      list = entries(from, to, filters)
      daily = daily_hours(list, from, to)
      buckets = {}
      (from..to).each { |date| (buckets[date.beginning_of_week] ||= []) << date }
      buckets.keys.sort.map do |week_start|
        days = buckets[week_start]
        available = 0.0
        planned = 0.0
        days.each do |date|
          user_ids.each do |user_id|
            capacity = day_capacity(user_id, date)
            next if capacity <= 0
            available += capacity
            planned += (daily[user_id] || {})[date] || 0.0
          end
        end
        utilization = available.zero? ? 0.0 : (planned / available * 100.0).round(1)
        first_day = days.first
        last_day = days.last
        actual = TimeEntry.where(:user_id => user_ids, :spent_on => first_day..last_day).sum(:hours).to_f
        { :start => first_day, :end => last_day, :label => week_label(first_day, last_day),
          :available => available.round(2), :planned => planned.round(2), :utilization => utilization,
          :actual => actual.round(2) }
      end
    end

    # Per-day free capacity (percent of the day capacity that is not allocated)
    # and how many people are on leave each day, for the availability calendar.
    def availability_heat(from, to, filters = {})
      from = from.to_date
      to = to.to_date
      user_ids = scope_user_ids(filters)
      list = entries(from, to, filters)
      daily = daily_hours(list, from, to)
      leave = upcoming_leave(from, to, filters)
      dates = (from..to).to_a
      free = {}
      on_leave = Hash.new(0)
      working = Hash.new(0)
      dates.each do |date|
        capacity = 0.0
        planned = 0.0
        user_ids.each do |user_id|
          day_cap = day_capacity(user_id, date)
          next if day_cap <= 0
          working[date] += 1
          capacity += day_cap
          planned += (daily[user_id] || {})[date] || 0.0
        end
        free[date] = capacity.zero? ? nil : [((capacity - planned) / capacity * 100.0).round, 0].max
        on_leave[date] = leave.count { |l| l[:from] <= date && l[:to] >= date }
      end
      { :dates => dates, :free => free, :on_leave => on_leave, :working => working }
    end

    # Axis label of a weekly trend bar: the Monday date for a whole Monday to
    # Sunday week, the real first and last day for a week clipped by the range.
    def week_label(first_day, last_day)
      if first_day == first_day.beginning_of_week && last_day == first_day + 6
        first_day.strftime('%b %d')
      else
        "#{first_day.strftime('%b %d')}\u2013#{last_day.strftime('%b %d')}"
      end
    end

    # Approved leave touching the range, soonest first.
    def upcoming_leave(from, to, filters = {})
      list = leave_entries(from.to_date, to.to_date, scope_user_ids(filters))
      list.map do |entry|
        { :user_id => entry.user_id, :title => entry.title,
          :from => entry.start_at.to_date, :to => entry.end_at.to_date }
      end.sort_by { |row| [row[:from], row[:user_id].to_i] }
    end

    # Employees above 80% of their capacity, worst first.
    def overbooked_resources(from, to, filters = {}, rows = nil)
      (rows || summary(from, to, filters)[:rows]).select { |row| row[:utilization] > 80.0 }
                                      .sort_by { |row| -row[:utilization] }
                                      .map do |row|
        { :user_id => row[:user_id], :utilization => row[:utilization],
          :shortage_days => row[:shortage_days], :overbooked => row[:utilization] > 100.0 }
      end
    end

    # Employees with unused capacity in the range, most free hours first.
    def unassigned_capacity(from, to, filters = {}, rows = nil)
      (rows || summary(from, to, filters)[:rows]).select { |row| row[:remaining] > 0.01 }
                                      .sort_by { |row| -row[:remaining] }
                                      .map do |row|
        { :user_id => row[:user_id], :remaining => row[:remaining], :utilization => row[:utilization] }
      end
    end

    # Entry count and hours per booking type in the range.
    def booking_summary(from, to, filters = {})
      from = from.to_date
      to = to.to_date
      list = entries(from, to, filters)
      ITEM_TYPES.filter_map do |type|
        items = list.select { |e| e.item_type == type }
        next nil if items.empty?
        hours = 0.0
        items.each { |entry| each_daily_hours(entry, from, to) { |_date, value| hours += value } }
        { :item_type => type, :count => items.size, :hours => hours.round(2) }
      end
    end

    # Allocations whose end date falls within +days+ after the range end.
    def expiring_allocations(from, to, filters = {}, within_days = nil)
      within_days = within_days.present? ? within_days.to_i : WkSetting.workforce('wf_expiring_allocation_days', 30).to_i
      within_days = 30 if within_days <= 0
      last_date = to.to_date + within_days
      allocations = WkWorkforceAllocation.where(:employee_id => scope_user_ids(filters))
                                         .where(:end_on => to.to_date..last_date)
                                         .where.not(:status => 'cancelled')
                                         .order(:end_on).to_a
      return [] if allocations.empty?
      project_names = Project.where(:id => allocations.map(&:project_id).uniq).pluck(:id, :name).to_h
      allocations.map do |allocation|
        { :user_id => allocation.employee_id, :project_id => allocation.project_id,
          :project => project_names[allocation.project_id].to_s, :end_on => allocation.end_on.to_date,
          :days_left => (allocation.end_on.to_date - to.to_date).to_i,
          :percent => allocation.allocation_percent.to_f, :hours => allocation.allocated_hours.to_f }
      end
    end

    # Per employee, per day utilisation band for the heatmap widget.
    def heatmap(from, to, filters = {})
      from = from.to_date
      to = to.to_date
      list = entries(from, to, filters)
      daily = daily_hours(list, from, to)
      result = {}
      scope_user_ids(filters).each do |user_id|
        bucket = daily[user_id] || {}
        result[user_id] = (from..to).map do |date|
          capacity = day_capacity(user_id, date)
          if capacity <= 0
            { :date => date, :utilization => 0.0, :band => 'off' }
          else
            utilization = ((bucket[date] || 0.0) / capacity * 100.0).round(1)
            { :date => date, :utilization => utilization, :band => band(utilization) }
          end
        end
      end
      result
    end

    # ---------- conflict check for the New Booking form ----------

    # Returns the conflicts a booking would create: an overlap with another
    # booking of the same employee, or a day pushed above capacity.
    def conflicts_for(booking)
      conflicts = []
      return conflicts if booking.nil? || booking.user_id.blank? || booking.start_at.blank? || booking.end_at.blank?

      from = booking.start_at.to_date
      to = booking.end_at.to_date
      others = WkResourceBooking.between(from, to).where(:user_id => booking.user_id)
      others = others.where.not(:id => booking.id) if booking.id.present?
      overlap = others.to_a.detect { |o| o.start_at < booking.end_at && o.end_at > booking.start_at }
      if overlap.present?
        conflicts << { :kind => 'overlap', :title => overlap.title, :start_at => overlap.start_at,
                       :end_at => overlap.end_at }
      end

      list = entries(from, to, :user_id => booking.user_id, :item_type => 'all')
      list = list.reject { |e| e.source == 'booking' && e.reference_id == booking.id } if booking.id.present?
      (from..to).each do |date|
        capacity = day_capacity(booking.user_id, date)
        next if capacity <= 0
        booked = list.select { |e| e.user_id == booking.user_id }.sum { |e| hours_on(e, date) }
        projected = booked + hours_overlapping(
          Entries.new(:start_at => booking.start_at, :end_at => booking.end_at, :item_type => booking.item_type), date
        )
        next unless projected > capacity + 0.001
        conflicts << { :kind => 'over_capacity', :date => date, :capacity => capacity,
                       :projected => projected.round(2) }
      end
      conflicts
    end
  end
end
