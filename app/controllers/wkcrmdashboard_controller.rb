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

class WkcrmdashboardController < WkcrmController

  menu_item	:wklead
  include WktimeHelper

  def index
    set_filter_session
    retrieve_date_range
  end

  def set_filter_session
    filters = [:period_type, :period, :from, :to]
    super(filters)
	end

  def graph(path=params[:gPath])
    data = {}
    setDateRange

    begin
      allowed_paths = Dir.glob(File.expand_path('../../views/wkcrmdashboard/*.rb', __FILE__)).map { |f| File.expand_path(f) }
      resolved = path.is_a?(String) ? allowed_paths.find { |f| File.basename(f) == File.basename(path) } : nil
      raise 'Invalid report path' unless resolved

      load(resolved)
      obj = getGraphModule(resolved)
      data = obj.chart_data({from: @from, to: @to})
      data[:url] = url_for(data[:url]) if data[:url].present?
    rescue
      data = {error: "404"}
    end

    if params[:gPath].blank?
      data[:gPath] = path
      return(data)
    else
      render(json: data)
    end
	end

  def setDateRange
		retrieve_date_range
		@from = params[:from].to_date if params[:from].present?
		@to = params[:to].to_date if params[:to].present?

		if @from.blank? && @to.blank?
			@to = User.current.today.end_of_month
			@from = User.current.today.end_of_month - 12.months + 1.days
		elsif @from.blank? && @to.present?
			@from = @to - 12.months + 1.days
		elsif @to.blank? && @from.present?
			@to = @from + 12.months - 1.days
		end
		@to = User.current.today if @to > User.current.today
	end

  def get_detail_report
    path = params[:gPath] if params[:gPath].present?
    data = nil
    setDateRange

    begin
      allowed_paths = Dir.glob(File.expand_path('../../views/wkcrmdashboard/*.rb', __FILE__)).map { |f| File.expand_path(f) }
      resolved = path.is_a?(String) ? allowed_paths.find { |f| File.basename(f) == File.basename(path) } : nil
      raise 'Invalid report path' unless resolved

      load(resolved)
      obj = getGraphModule(resolved)
      data = obj.get_detail_report({from: @from, to: @to})
    rescue
      data = {error: "404"}
    end

		render(json: (data || {}))
	end
	private

	def getGraphModule(path)
		Object.new.extend(("Wkcrmdashboard::"+(File.basename(path, ".rb")).camelize).constantize)
	end
end