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
module WkpublicholidayHelper
  include WktimeHelper
  include WkcrmenumerationHelper

  def selectLocation(model, locId)
    ddArray = Array.new
    ddValues = model.all
    unless ddValues.blank?
        ddValues.each do | entry |
            ddArray << [ entry.name, entry.id ]
            locId = entry.id if locId.nil? && entry.is_default?
        end
    end
    ddArray.unshift(["","0"],[l(:label_all_locations),'All'])
    options_for_select(ddArray, :selected => locId)
  end

  def month_names
    I18n.t('date.month_names')[1..12]
  end

  def weekday_names
    I18n.t('date.day_names')
  end

  # "Same date every year · Every year on 1 January"
  def holiday_repeats_label(holiday)
    case holiday.recurrence.to_s
    when 'fixed_date'
      day = holiday.day_of_month.presence || holiday.holiday_date&.day
      month = holiday.month.presence || holiday.holiday_date&.month
      "#{l(:label_wk_same_date_every_year)} · #{l(:label_wk_every_year_on, :day => day, :month => month_names[month.to_i - 1])}"
    when 'nth_weekday'
      "#{l(:label_wk_weekday_rule_yearly)} · #{weekday_names[holiday.weekday.to_i]}"
    when 'per_year'
      l(:label_wk_repeats) + ' · ' + l(:label_wk_holiday_date_changes_every_year)
    else
      l(:label_wk_one_time)
    end
  end

  # The short repeat line of the occurrence page: "Every year on the same date".
  def holiday_repeats_short(holiday)
    case holiday.recurrence.to_s
    when 'fixed_date' then l(:label_wk_repeats_yearly)
    when 'nth_weekday' then l(:label_wk_weekday_rule_yearly)
    when 'per_year' then l(:label_wk_holiday_date_changes_every_year)
    else l(:label_wk_one_time)
    end
  end

  def holiday_invalid_date_label(holiday)
    case holiday.day_rule.to_s
    when 'previous_day' then l(:label_wk_use_day_before)
    when 'next_day' then l(:label_wk_use_day_after)
    else l(:label_wk_no_holiday_that_year)
    end
  end

  def holiday_free_day_label(holiday)
    case holiday.free_day_rule.to_s
    when 'next_working_day' then l(:label_wk_next_working_day)
    when 'nearest_working_day' then l(:label_wk_nearest_working_day)
    when 'previous_working_day' then l(:label_wk_previous_working_day)
    else l(:label_wk_not_moved)
    end
  end

  def user_stamp(user_id, time)
    user = User.where(:id => user_id).first
    stamp = time.present? ? time.strftime('%d/%m/%Y %I:%M %p') : ''
    user.present? ? "#{user.name} · #{stamp}" : stamp
  end

  # The change history of a holiday: created and published, newest first.
  def holiday_history(holiday)
    entries = []
    entries << { :title => l(:label_wk_published), :user => User.where(:id => holiday.updated_by_user_id).first&.name.to_s, :time => holiday.published_at || holiday.updated_at }
    entries << { :title => l(:label_wk_created), :user => User.where(:id => holiday.created_by_user_id).first&.name.to_s, :time => holiday.created_at }
    entries.compact.reject { |e| e[:time].nil? }.sort_by { |e| e[:time] }.reverse
  end
end
