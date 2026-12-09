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

require 'net/http'
require 'json'

class WkexchangerateController < WkbillingController

  menu_item :wkcrmenumeration

  before_action :check_perm_and_redirect, :only => [:sync_rates]

	def index
		entries = WkExCurrencyRate.all
		formPagination(entries)
	end

	def update
		arrId = WkExCurrencyRate.all.pluck(:id)
		manual_flags = params[:is_manual] || {}
		row_keys      = Array(params[:row_key])
		exrate_ids    = Array(params[:exrate_id])
		from_currency = Array(params[:from_currency])
		to_currency   = Array(params[:to_currency])
		rates         = Array(params[:rate])

		exrate_ids.each_with_index do |exrate_id, i|
			if exrate_id.blank?
				curExchanges = WkExCurrencyRate.new
			else
				curExchanges = WkExCurrencyRate.find_by(:id => exrate_id.to_i)
				next if curExchanges.nil?
				arrId.delete(exrate_id.to_i)
			end

			curExchanges.from_c = from_currency[i]
			curExchanges.to_c = to_currency[i]
			curExchanges.ex_rate = rates[i]
			curExchanges.is_manual = manual_flags[row_keys[i].to_s].to_s == '1'
			curExchanges.save

			if curExchanges.from_c.present? && curExchanges.to_c.present? && curExchanges.ex_rate.present?
				WkExchangeRateHistory.create(
					from_c: curExchanges.from_c,
					to_c: curExchanges.to_c,
					ex_rate: curExchanges.ex_rate,
					rate_date: Date.current,
					provider: curExchanges.is_manual ? 'manual' : 'updated',
					is_manual: curExchanges.is_manual
				)
			end
		end

		if !arrId.blank?
			WkExCurrencyRate.where(:id => arrId).delete_all
		end

		redirect_to :controller => 'wkexchangerate',:action => 'index' , :tab => 'wkexchangerate'
		flash[:notice] = l(:notice_successful_update)
	end

	def sync_rates
		provider = Setting.plugin_redmine_wktime['wktime_fx_provider'].presence || 'frankfurter'
		api_key  = Setting.plugin_redmine_wktime['wktime_fx_api_key'].to_s.strip
		updated  = 0

		WkExCurrencyRate.where(is_manual: false).group_by(&:from_c).each do |from_c, rows|
			next if from_c.blank?
			rates = fetch_rates_for(provider, from_c, api_key)
			next if rates.blank?

			rows.each do |row|
				rate_val = rates[row.to_c.to_s.upcase] || rates[row.to_c.to_s.downcase]
				next unless rate_val
				row.update(ex_rate: rate_val)
				WkExchangeRateHistory.create(
					from_c: row.from_c,
					to_c: row.to_c,
					ex_rate: rate_val,
					rate_date: Date.current,
					provider: provider,
					is_manual: false
				)
				updated += 1
			end
		end

		flash[:notice] = "Synced #{updated} exchange rate(s) via #{provider}."
		redirect_to :controller => 'wkexchangerate', :action => 'index', :tab => 'wkexchangerate'
	rescue => e
		flash[:error] = "Sync failed: #{e.message}"
		redirect_to :controller => 'wkexchangerate', :action => 'index', :tab => 'wkexchangerate'
	end

	private

	def fetch_rates_for(provider, base_currency, api_key)
		base = base_currency.to_s.upcase
		if provider.to_s.start_with?('custom:')
			cp_name = provider.sub('custom:', '')
			custom_list = JSON.parse(Setting.plugin_redmine_wktime['wktime_fx_custom_providers'].presence || '[]') rescue []
			cp = custom_list.find { |p| p['name'] == cp_name }
			return {} unless cp && cp['url'].present?
			effective_key = api_key.presence || cp['key'].to_s
			url = cp['url'].gsub('{base}', base).gsub('{key}', effective_key)
		else
			url = case provider
			when 'fawazahmed0'
				"https://cdn.jsdelivr.net/npm/@fawazahmed0/currency-api@latest/v1/currencies/#{base.downcase}.json"
			when 'er_api_open'
				"https://open.er-api.com/v6/latest/#{base}"
			when 'er_api_key'
				"https://v6.exchangerate-api.com/v6/#{api_key}/latest/#{base}"
			else
				"https://api.frankfurter.app/latest?from=#{base}"
			end
		end

		begin
			uri = URI.parse(url)
		rescue URI::InvalidURIError
			return {}
		end
		return {} unless uri.is_a?(URI::HTTP)

		resp = WkSafeHttp.get(url)
		return {} unless resp.is_a?(Net::HTTPSuccess)
		data = JSON.parse(resp.body)
		if provider == 'fawazahmed0'
			data[base.downcase] || {}
		elsif provider == 'er_api_open' || provider == 'er_api_key'
			data['rates'] || data['conversion_rates'] || {}
		else
			data['rates'] || {}
		end
	end

	public

	def formPagination(entries)
		@entry_count = entries.count
        setLimitAndOffset()
		@curentry = entries.limit(@limit).offset(@offset)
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

end
