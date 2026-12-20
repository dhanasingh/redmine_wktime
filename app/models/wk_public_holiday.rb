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

class WkPublicHoliday < ApplicationRecord
  include LocationScoped

  belongs_to :location, class_name: 'WkLocation'
  scope :getHolidays, ->(userID, holiday){
    unscoped
    .joins("LEFT JOIN wk_users ON wk_users.location_id = wk_public_holidays.location_id" + get_comp_con('wk_users'))
    .where("wk_users.user_id = #{userID} AND holiday_date = '#{holiday}'")
  }

  def self.publicHolidayDetails(from, to, userID)
    WkPublicHoliday.unscoped
    .joins("LEFT JOIN wk_users ON wk_users.user_id = '#{userID}'" + get_comp_con('wk_users'))
    .where("(wk_public_holidays.location_id = wk_users.location_id OR wk_public_holidays.location_id IS NULL) AND holiday_date BETWEEN ? AND ?", from, to)
  end

  STATUSES = %w[draft pending_approval scheduled published inactive archived].freeze
  RECURRENCES = %w[once fixed_date nth_weekday per_year].freeze
  LENGTHS = %w[full half].freeze
  FREE_DAY_RULES = %w[none next_working_day nearest_working_day previous_working_day].freeze
  AUDIENCES = %w[everyone selected].freeze
  INVALID_DATE_RULES = %w[skip previous_day next_day].freeze

  belongs_to :calendar, :class_name => 'WkHolidayCalendar', :foreign_key => 'calendar_id', :optional => true
  belongs_to :category, :class_name => 'WkHolidayCategory', :foreign_key => 'category_id', :optional => true
  has_many :occurrences, :class_name => 'WkHolidayOccurrence', :foreign_key => 'holiday_id'

  # The date the holiday falls on in a given year.
  def self.occurrence_in(holiday, year)
    year = year.to_i
    case holiday.recurrence.to_s
    when 'once'
      holiday.holiday_date if holiday.holiday_date.present? && holiday.holiday_date.year == year
    when 'nth_weekday'
      nth_weekday_date(year, holiday.month, holiday.which_week, holiday.weekday)
    when 'per_year'
      occurrence = holiday.occurrences.where(:year => year).first
      occurrence.present? ? occurrence.start_on : nil
    else
      begin
        Date.new(year, holiday.holiday_date.month, holiday.holiday_date.day)
      rescue ArgumentError
        nil
      end
    end
  end

  # The n-th weekday of a month: which_week -1 is the last one.
  def self.nth_weekday_date(year, month, which_week, weekday)
    return nil if month.blank? || weekday.blank?
    first = Date.new(year.to_i, month.to_i, 1)
    weekday = weekday.to_i
    offset = (weekday - first.wday) % 7
    if which_week.to_i == -1
      last_day = first.end_of_month
      last_day - ((last_day.wday - weekday) % 7)
    else
      date = first + offset + (which_week.to_i - 1) * 7
      date.month == month.to_i ? date : nil
    end
  rescue ArgumentError
    nil
  end

  def calendar_name
    calendar.present? ? calendar.name : ''
  end

  def applies_to_everyone?
    audience.to_s != 'selected'
  end
end
