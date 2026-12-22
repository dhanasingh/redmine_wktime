# ERPmine - ERP for service industry
# Copyright (C) 2011-  Adhi software pvt ltd
#
# This program is free software; you can redistribute it and/or
# modify it under the terms of the GNU General Public License
# as published by the Free Software Foundation; either version 2
# of the License, or (at your option) any later version.
#
# This program is distributed in the hope that it will be useful,
# but WITHOUT ANY WARRANTY; without even the implied warranty of
# MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
# GNU General Public License for more details.
#
# You should have received a copy of the GNU General Public License
# along with this program; if not, write to the Free Software
# Foundation, Inc., 51 Franklin Street, Fifth Floor, Boston, MA  02110-1301, USA.
class WkpublicholidayController < WkbaseController

  menu_item :wkattendance

  before_action :check_holiday_setup_perm, :only => [:calendar_show, :calendar_new, :calendar_edit,
                                                     :calendar_assign, :assignment_end, :calendar_archive,
                                                     :category_new, :category_edit]

  # Holiday setup pages belong to the HR administrators: the same gate the
  # calendar and category forms already apply when they are saved.
  def check_holiday_setup_perm
    render_403 unless validateERPPermission('A_ATTEND') || validateERPPermission('A_EMP')
  end

	def index
		@year ||= User.current.today.year
		@month ||= User.current.today.month
		set_filter_session
		if getSession(:year) and getSession(:year).to_i > 1900
			@year = getSession(:year).to_i
			if getSession(:month)
				@month = getSession(:month).to_i
			end
		end
		# Permission filtering is applied automatically by the location default_scope
		# (LocationScoped) on list actions. For restricted users, don't force the org
		# default location; just honour an explicitly picked location.
		# No location picked => show all holidays (permission scope still applies).
		# Don't fall back to the org default location, so blank means "All".
		location = nil
		locationId = getSession(:location_id).present? ?  getSession(:location_id) : (location.blank? ? nil : location.id)

		entries = WkPublicHoliday.all
		if locationId == "0"
			entries = WkPublicHoliday.where(location_id: nil)
		elsif locationId == "All"
			entries = WkPublicHoliday.where("location_id IS NOT NULL")
		elsif !locationId.blank? && !(["0", "All"].include? locationId)
			entries = WkPublicHoliday.where(:location_id => WkLocation.subtree_ids(locationId))
		end
		@locationId = locationId.blank? ? "All" :  locationId
		if getSession(:month).present?
			month_beginning = Date.new(@year, @month)
			month_ending = month_beginning.end_of_month
			entries = entries.where(:holiday_date => month_beginning..month_ending)
		else
			unless getSession(:year).blank?
				@year_from = getSession(:year).to_i
			else
				@year_from ||= User.current.today.year
			end
			startMonth = Date.civil(@year_from, 1, 1)
			endMonth = Date.civil(@year_from, 12, 31)
			entries = entries.where(:holiday_date => startMonth..(endMonth))
		end
		@view = params[:view].presence || 'month'
		@employee = @employee_id.present? ? User.find_by(:id => @employee_id) : nil
		@country_code = params[:country_code].presence
		@region_code = params[:region_code].presence
		if @country_code.present? || @region_code.present?
			addresses = WkAddress.all
			addresses = addresses.select { |a| a.country.to_s == @country_code } if @country_code.present?
			addresses = addresses.select { |a| a.state.to_s == @region_code } if @region_code.present?
			location_ids = WkLocation.where(:address_id => addresses.map(&:id)).pluck(:id)
			entries = location_ids.any? ? entries.where(:location_id => location_ids) : entries.where(:id => nil)
		end
		@country_codes = WkAddress.where.not(:country => [nil, '']).distinct.order(:country).pluck(:country)
		@region_codes = WkAddress.where.not(:state => [nil, '']).distinct.order(:state).pluck(:state)
		@department_id = params[:department_id].presence
		@employee_id = params[:employee_id].presence
		@employee = @employee_id.present? ? User.find_by(:id => @employee_id) : nil
		if @employee_id.present? || @department_id.present?
			user = @employee_id.present? ? User.find_by(:id => @employee_id) : nil
			if user.nil? && @department_id.present?
				ids = WkUser.where(:department_id => @department_id).pluck(:user_id)
				user = User.where(:id => ids).order(:id).first
			end
			calendar = user.present? ? WkHolidayCalendar.for_user(user, @year.to_i) : nil
			if calendar.present?
				location_ids = calendar.location_id_list
				entries = location_ids.any? ? entries.where(:location_id => location_ids) : entries
			end
		end
		@q = params[:q].to_s.strip
		@category = params[:category].presence
		if @q.present?
			needle = @q.downcase
			entries = entries.select { |e| e.description.to_s.downcase.include?(needle) }
		end
		if @category == 'optional'
			entries = entries.select { |e| e.is_optional }
		elsif @category == 'public'
			entries = entries.select { |e| !e.is_optional }
		end
		entries = entries.order(:holiday_date)
		@month_start = Date.new(@year.to_i, @month.to_i, 1)
		@month_end = @month_start.end_of_month
		@month_items = month_holiday_items(@month_start, @month_end)

		respond_to do |format|
			format.html do
				formPagination(entries)
				render :layout => !request.xhr?
			end
			format.csv do
				headers = {date: l(:label_date), location: l(:field_location), description: l(:label_wk_description)}
				data = entries.map{|e| {date: e.holiday_date, location: e&.location&.name, description: e.description}}
				send_data(csv_export(headers: headers, data: data), type: "text/csv; header=present", filename: "hoildays.csv")
			end
		end
	end

	# The holidays and the multi-day occurrences clipped to the given month:
	# one entry per holiday, with the date range, the day count, the category
	# colour band and the calendar it belongs to.
	def month_holiday_items(from, to)
		categories = WkHolidayCategory.pluck(:id, :name, :color).each_with_object({}) { |(id, name, color), h| h[id] = { :name => name, :color => color } }
		locations = WkLocation.pluck(:id, :name).to_h
		items = []
		occurrences = WkHolidayOccurrence.where(:status => 'active').where('start_on <= ? AND end_on >= ?', to, from).to_a
		occurrences.each do |occ|
			holiday = WkPublicHoliday.find_by(:id => occ.holiday_id)
			next if holiday.nil?
			items << holiday_item(holiday, occ.start_on.to_date, occ.end_on.to_date, occ.id, categories, locations)
		end
		covered = occurrences.map(&:holiday_id)
		WkPublicHoliday.where(:holiday_date => from..to).where.not(:id => covered).order(:holiday_date).each do |holiday|
			items << holiday_item(holiday, holiday.holiday_date.to_date, holiday.holiday_date.to_date, nil, categories, locations)
		end
		items.sort_by { |item| [item[:from], item[:name].to_s] }
	end

	def holiday_item(holiday, from, to, occurrence_id, categories, locations)
		category = categories[holiday.category_id.to_i]
		colour = category.present? ? category[:color].to_s : ''
		colour = holiday.is_optional ? 'orange' : 'blue' unless WkHolidayCategory::BANDS.include?(colour)
		{ :id => occurrence_id || holiday.id, :occurrence_id => occurrence_id,
		  :name => holiday.description.to_s, :from => from, :to => to,
		  :days => (to - from).to_i + 1, :optional => holiday.is_optional,
		  :category => category.present? ? category[:name] : (holiday.is_optional ? l(:label_wk_optional_holiday) : l(:label_wk_public_holiday_kind)),
		  :colour => colour, :calendar => locations[holiday.location_id.to_i] }
	end

	def update
		count = 0
		errorMsg = ""
		arrId = Array.new
		unless params[:actual_ids].blank?
			arrId = params[:actual_ids].split(",").map { |s| s.to_i }
		end
		for i in 0..params[:ph_id].length-1
			if params[:ph_id][i].blank?
				publicHoliday = WkPublicHoliday.new
			else
				publicHoliday = WkPublicHoliday.find(params[:ph_id][i].to_i)
				arrId.delete(params[:ph_id][i].to_i)
			end
			publicHoliday.holiday_date = params[:holiday_date][i]
			publicHoliday.location_id = !(params.has_key? 'location_id') || params[:location_id][i] == "0" ? nil : params[:location_id][i]
			publicHoliday.description = params[:description][i]
			publicHoliday.is_optional = params[:is_optional].present? && params[:is_optional][i].to_s == '1'
			if publicHoliday.new_record?
				publicHoliday.created_by_user_id = User.current.id
			end
			publicHoliday.updated_by_user_id = User.current.id
			publicHoliday.save()
		end

		if !arrId.blank?
			arrId.each do |id|
				des = WkPublicHoliday.find(id)
				if des.destroy
					count = count + 1
				else
					errorMsg = errorMsg + des.errors.full_messages.join("<br>")
				end
			end

		end

		redirect_to :controller => 'wkpublicholiday',:action => 'index' , :tab => 'leave'
		flash[:notice] = l(:notice_successful_update)
		flash[:error] = errorMsg unless errorMsg.blank?
	end

  # One holiday calendar with the holidays of its year.
  def calendar_show
    @calendar = WkHolidayCalendar.find_by(:id => params[:id])
    if @calendar.nil?
      render_404
      return
    end
    year = @calendar.year.to_i
    @holidays = WkPublicHoliday.where(:holiday_date => Date.new(year, 1, 1)..Date.new(year, 12, 31))
                               .order(:holiday_date).to_a
    @assignments = WkHolidayAssignment.where(:holiday_calendar_id => @calendar.id).order(:id).to_a
    load_calendar_lookups
  end

  def calendar_new
    @calendar = WkHolidayCalendar.new(:year => Date.current.year, :country_code => nil)
    load_calendar_lookups
    render :calendar_form
  end

  def calendar_edit
    @calendar = WkHolidayCalendar.find_by(:id => params[:id])
    if @calendar.nil?
      render_404
      return
    end
    load_calendar_lookups
    render :calendar_form
  end

  # Ends an assignment on the chosen date: the calendar stops applying.
  def assignment_end
    assignment = WkHolidayAssignment.find_by(:id => params[:id])
    if assignment.nil?
      render_404
      return
    end
    assignment.effective_to = params[:end_on].present? ? params[:end_on] : Date.current
    assignment.active = false
    assignment.save(:validate => false)
    flash[:notice] = l(:notice_successful_update)
    redirect_to action: 'calendar_show', id: assignment.holiday_calendar_id
  end

  # Assigns the calendar from the calendar page.
  def calendar_assign
    calendar = WkHolidayCalendar.find_by(:id => params[:id])
    if calendar.nil?
      render_404
      return
    end
    attrs = params[:assignment] || {}
    kind = attrs[:target_kind].presence || 'organization'
    assignment = WkHolidayAssignment.new
    assignment.holiday_calendar_id = calendar.id
    assignment.target_kind = kind
    assignment.assignment_role = attrs[:assignment_role].presence || 'primary'
    assignment.effective_from = attrs[:effective_from].presence
    assignment.effective_to = attrs[:effective_to].presence
    assignment.note = attrs[:note]
    assignment.target_id = case kind
                           when 'location' then attrs[:target_id_location]
                           when 'department' then attrs[:target_id_department]
                           when 'group' then attrs[:target_id_group]
                           when 'employee' then attrs[:target_id_employee]
                           end
    assignment.target_value = case kind
                              when 'country' then attrs[:target_code_country]
                              when 'region' then attrs[:target_code_region]
                              end
    assignment.active = true
    assignment.created_by_user_id = User.current.id
    if assignment.save
      flash[:notice] = l(:notice_successful_update)
    else
      flash[:error] = assignment.errors.full_messages.join('<br>')
    end
    redirect_to action: 'calendar_show', id: calendar.id
  end

  def calendar_archive
    calendar = WkHolidayCalendar.find_by(:id => params[:id])
    if calendar.nil?
      render_404
      return
    end
    calendar.update(:active => false)
    WkHolidayAssignment.where(:holiday_calendar_id => calendar.id).update_all(:active => false)
    flash[:notice] = l(:notice_successful_update)
    redirect_to action: 'calendars'
  end

  def category_new
    @category = WkHolidayCategory.new
    render :category_form
  end

  def category_edit
    @category = WkHolidayCategory.find_by(:id => params[:id])
    if @category.nil?
      render_404
      return
    end
    render :category_form
  end

  def load_calendar_lookups
    @locations = WkLocation.order(:name).to_a
    @departments = WkCrmEnumeration.where(:enum_type => 'DP').order(:name).to_a
    @groups = WkHolidayGroup.order(:name).to_a
    @users = User.active.order(:firstname, :lastname).to_a
  end

	def calendars
		@calendars = WkHolidayCalendar.order(:year => :desc, :name => :asc).to_a
		@locations = WkLocation.order(:name).to_a
		@rows = @calendars.map do |cal|
			loc_ids = cal.location_id_list
			countries = loc_ids.map do |id|
				loc = WkLocation.where(:id => id).first
				next nil if loc.nil? || loc.address_id.blank?
				addr = WkAddress.where(:id => loc.address_id).first
				next nil if addr.nil?
				[addr.country, addr.state].reject(&:blank?).join(' / ')
			end.compact.uniq
			assignments = WkHolidayAssignment.where(:holiday_calendar_id => cal.id, :active => true).to_a
			assigned = assignments.map do |a|
				case a.target_kind
				when 'global' then l(:label_wk_whole_organization)
				when 'department' then WkCrmEnumeration.where(:id => a.target_id).pluck(:name).first.to_s
				when 'location' then WkLocation.where(:id => a.target_id).pluck(:name).first.to_s
				when 'group' then WkHolidayGroup.where(:id => a.target_id).pluck(:name).first.to_s
				when 'employee' then User.where(:id => a.target_id).pluck(:firstname, :lastname).map { |f, l| "#{f} #{l}" }.first.to_s
				else a.target_value.to_s
				end
			end.reject(&:blank?).uniq
			leave_calendar = WkLeaveCalendar.where(:active => true).to_a.detect { |lc| (lc.location_id_list & loc_ids).any? }
			holidays = WkPublicHoliday.where(:holiday_date => Date.new(cal.year, 1, 1)..Date.new(cal.year, 12, 31)).to_a.select do |h|
				loc_ids.empty? ? h.location_id.blank? : loc_ids.include?(h.location_id.to_i)
			end
			{ :calendar => cal, :country_region => countries.join(', '),
			  :assigned_to => assigned.join(', '),
			  :working_days => leave_calendar.present? ? leave_calendar.working_days : '',
			  :holidays => holidays.size }
		end
	end

	def calendar_save
		unless validateERPPermission('A_ATTEND') || validateERPPermission('A_EMP')
			render_403
			return
		end
		calendar = params[:id].present? ? WkHolidayCalendar.find_by(:id => params[:id]) : WkHolidayCalendar.new
		if calendar.nil?
			render_403
			return
		end
		calendar.name = params[:calendar][:name]
		calendar.year = params[:calendar][:year].presence || Date.current.year
		calendar.location_ids = Array(params[:calendar][:location_ids]).reject(&:blank?).join(',')
		calendar.active = params[:calendar][:active].to_s == '1'
		calendar.code = params[:calendar][:code].to_s.presence
		calendar.country_code = params[:calendar][:country_code].to_s.presence
		calendar.region_code = params[:calendar][:region_code].to_s.presence
		calendar.description = params[:calendar][:description].to_s.presence
		calendar.optional_holidays_per_year = params[:calendar][:optional_holidays_per_year].presence
		calendar.selection_deadline = params[:calendar][:selection_deadline].presence
		calendar.managed_by = params[:calendar][:managed_by].to_s.presence
		if params[:calendar].key?(:working_day_list) || params[:calendar][:working_days_submitted].to_s == '1'
			days = Array(params[:calendar][:working_day_list]).reject(&:blank?).map(&:to_i).uniq.sort
			calendar.working_days = days.join(',')
		elsif params[:calendar][:working_days].present?
			calendar.working_days = Array(params[:calendar][:working_days]).reject(&:blank?).map(&:to_i).uniq.sort.join(',')
		end
		calendar.selection_deadline_days = params[:calendar][:selection_deadline_days].presence
		if calendar.save
			flash[:notice] = l(:notice_successful_update)
		else
			flash[:error] = calendar.errors.full_messages.join('<br>')
		end
		redirect_to action: 'calendars'
	end

	def calendar_destroy
		unless validateERPPermission('A_ATTEND') || validateERPPermission('A_EMP')
			render_403
			return
		end
		WkHolidayCalendar.find_by(:id => params[:id])&.destroy
		flash[:notice] = l(:notice_successful_delete)
		redirect_to action: 'calendars'
	end

	# Optional holidays: the selection window of every optional holiday.
	def selections
		@holidays = WkPublicHoliday.where(:is_optional => true).order(:holiday_date).to_a
		@calendars = WkHolidayCalendar.order(:year => :desc).to_a
	end

	# Close the selection window of a calendar.
	def selections_close
		calendar = WkHolidayCalendar.find_by(:id => params[:calendar_id])
		if calendar.present?
			calendar.update(:selection_deadline => Date.current)
			flash[:notice] = l(:notice_successful_update)
		end
		redirect_to action: 'selections'
	end

	def categories
		@categories = WkHolidayCategory.order(:sort_order, :name).to_a
		@category_holidays = @categories.each_with_object({}) do |cat, acc|
			acc[cat.id] = if cat.chosen_by_employees
				WkPublicHoliday.where(:is_optional => true).count
			else
				WkPublicHoliday.where(:is_optional => false).count
			end
		end
	end

	def category_save
		unless validateERPPermission('A_ATTEND') || validateERPPermission('A_EMP')
			render_403
			return
		end
		category = params[:id].present? ? WkHolidayCategory.find_by(:id => params[:id]) : WkHolidayCategory.new
		if category.nil?
			render_403
			return
		end
		attrs = params[:category] || {}
		category.color = attrs[:color].to_s.presence
		category.default_audience = (attrs[:audience].presence || attrs[:default_audience]).to_s.presence
		category.sort_order = attrs[:sort_order].to_s.presence
		category.description = attrs[:description].to_s.presence
		category.day_off = attrs[:non_working].to_s == '1' || attrs[:day_off].to_s == '1'
		category.not_counted_as_leave = attrs[:affects_leave].to_s == '1' || attrs[:not_counted_as_leave].to_s == '1'
		category.chosen_by_employees = attrs[:requires_selection].to_s == '1' || attrs[:chosen_by_employees].to_s == '1'
		category.needs_approval = attrs[:requires_approval].to_s == '1'
		category.compensatory = attrs[:working_day].to_s == '1'
		category.name = params[:category][:name]
		category.code = params[:category][:code]
		category.active = params[:category][:active].to_s == '1'
		if category.save
			flash[:notice] = l(:notice_successful_update)
		else
			flash[:error] = category.errors.full_messages.join('<br>')
		end
		redirect_to action: 'categories'
	end

	def category_destroy
		unless validateERPPermission('A_ATTEND') || validateERPPermission('A_EMP')
			render_403
			return
		end
		WkHolidayCategory.find_by(:id => params[:id])&.destroy
		flash[:notice] = l(:notice_successful_delete)
		redirect_to action: 'categories'
	end

	def formPagination(entries)
		@entry_count = entries.count
        setLimitAndOffset()
		@phEntry = entries.limit(@limit).offset(@offset)
	end

	def setLimitAndOffset
		if api_request?
			@offset, @limit = api_offset_and_limit
			if !params[:limit].blank?
				@limit = params[:limit]
			end
			if !params[:offset].blank?
				@offset = params[:offset]
			end
		else
			@entry_pages = Paginator.new @entry_count, per_page_option, params['page']
			@limit = @entry_pages.per_page
			@offset = @entry_pages.offset
		end
	end

	def set_filter_session
		filters = [:location_id, :month, :year]
		super(filters, {:year => @year, :month => @month})
	end
end
