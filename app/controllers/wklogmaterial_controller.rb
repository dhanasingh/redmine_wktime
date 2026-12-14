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

class WklogmaterialController < TimelogController

	prepend_before_action :change_params_controller
  before_action :require_login
	accept_api_auth :load_spent_type, :index, :spent_log, :modify_product_dd, :create, :update
  helper :queries
  include QueriesHelper

  def index
		return render_404 unless api_request?
		super
		respond_to do |format|
			format.api {
				render(layout: "wklogmaterial/material_index") if (["M", "A"] + Array(call_hook(:modify_product_log_type)).flat_map { |type| type.to_s.split }).include?(params[:spent_type])
			}
    end
  end

  def modify_product_dd
		pctArr = ""
		productDetail = []
		productType = 'I'
		hookLogType = 'A'
		hookType = call_hook(:modify_product_log_type, :params => params)
		unless hookType[0].blank?
			hookLogType = hookType[0]
		end
		wklogmatterial_helper = Object.new.extend(WklogmaterialHelper)
		wkasset_helper = Object.new.extend(WkassetHelper)
		rateper = wkasset_helper.getRatePerHash(false)
		if params[:ptype] == "product"
			logType =  params[:log_type] == 'M' ? 'I' : params[:log_type]
			pctObj = WkProduct.where("product_type = ? or product_type is null", logType).order(:name)
		elsif params[:ptype] == "brand_id"
			pObj = WkProduct.find(params[:id].to_i)
			pctObj = pObj.brands.order(:name)
		elsif params[:ptype] == "product_item"
			productType = params[:log_type]
			location = params[:location_id]
			currentEntry = WkMaterialEntry.visible.find_by(id: params[:matterial_entry_id]) if params[:matterial_entry_id].present?
			pctObj = wklogmatterial_helper.mergePItemInvItemQuery(params[:id], productType, location, currentEntry&.inventory_item_id)
		elsif params[:ptype] == "product_model_id"
			unless params[:id].blank? || params[:id].to_i < 1
				pObj = WkBrand.find(params[:id].to_i)
				pctObj = pObj.product_models.where(:product_id => params[:product_id].to_i).order(:name)
			else
				pctObj = []
			end
		elsif params[:ptype] == "product_attribute_id"
			pObj = WkProduct.find(params[:id].to_i)
			pctObj = pObj.product_attributes.order(:name)
		elsif params[:ptype] == "uom_id"
			pctObj = WkInventoryItem.find(params[:id].to_i)	unless params[:id].blank?
		else
			productType = params[:log_type]
			if productType == 'A' || productType == hookLogType
				pctObj = WkAssetProperty.where(:inventory_item_id => params[:id].to_i) unless params[:id].blank?
			else
				pctObj = WkInventoryItem.find(params[:id].to_i) unless params[:id].blank?
			end
		end

		if params[:ptype] == "product_item"
			attributeNames = WkInventoryItem.attribute_names_by_id(pctObj.map(&:id))
			pctObj.each do | entry|
				product = {}
				if productType == 'A' || productType == hookLogType
					if params[:module_type] == 'invoice'
						product = {value: entry.product_id.to_s+'_ '+entry.id.to_s, label: entry.asset_name.to_s() + ' - ' + entry.rate.to_s() + ' - ' + rateper[entry.rate_per].to_s()}
					else
						product = {value: entry.id, label: entry.asset_name.to_s() + ' - ' + entry.rate.to_s() + ' - ' + rateper[entry.rate_per].to_s()}
					end
				else
					attributeName = attributeNames[entry.id] || ''
					if params[:module_type] == 'invoice'
						product = {value: entry.product_id.to_s+'_ '+entry.id.to_s, label: entry.brand_name.to_s() +' - '+ entry.product_model_name.to_s() +' - '+ entry.part_number.to_s() +' - '+ attributeName  +' - '+  (entry.currency.to_s() + ' ' +  entry.selling_price.to_s() +' - '+ (entry.serial_number.to_s() + entry.running_sn.to_s() + ' - qty ' + entry.available_quantity.to_s()))}
					else
						product = {value: entry.id, label: entry.brand_name.to_s() +' - '+ entry.product_model_name.to_s() +' - '+ attributeName +' - '+ entry.part_number.to_s() +' - '+  (entry.currency.to_s() + ' ' +  entry.selling_price.to_s() +' - '+ (entry.serial_number.to_s() + entry.running_sn.to_s()))}
					end
				end
				productDetail << product
			end
		elsif params[:ptype] == "inventory_item"
			if (productType == 'A' || productType == hookLogType) && !pctObj.blank?
				pctObj.each do | entry|
					product = {}
					unitLabel = '/ ' + rateper[entry.rate_per].to_s()
					product = {inventory_item_id: entry.inventory_item_id, available_quantity: entry.inventory_item.available_quantity,
						cost_price: entry.inventory_item.cost_price, currency: entry.inventory_item.currency, rate: entry.rate,
						unitLabel: unitLabel}
					productDetail << product
				end
			else
				productDetail << {id: pctObj.id, available_quantity: pctObj.available_quantity, cost_price: pctObj.cost_price,
					currency: pctObj.currency, selling_price: pctObj.selling_price, serial_number: pctObj.serial_number, running_sn: pctObj.running_sn, total_quantity: pctObj.total_quantity}	unless pctObj.blank?
			end
		elsif params[:ptype] == "product_attribute"
			productDetail << {id: pctObj.id, available_quantity: pctObj.available_quantity, cost_price: pctObj.cost_price,
				currency: pctObj.currency, selling_price: pctObj.selling_price}	unless pctObj.blank?
		elsif params[:ptype] == "uom_id"
				productDetail << {value: pctObj.uom_id, label: pctObj.uom.blank? ? "" : pctObj.uom.name}	unless pctObj.blank?
		else
			pctObj.each do | entry|
				productDetail << {value: entry.id, label: entry.name}
			end
		end
		respond_to do |format|
			format.text {
				productDetail.each do |entry|
					pct = ""
					entry.each{|key, value| pct += value.to_s + ',' }
					pct.slice!(pct.length - 1)
					pctArr << pct + "\n"
				end
				render plain: pctArr
			}
			format.api { render json: productDetail }
		end
	end

	def load_spent_type
		wklogtime_helper = Object.new.extend(WklogmaterialHelper)
		spentTypeHash = wklogtime_helper.getLogHash
		respond_to do |format|
			format.text  {
				spentTypes = ""
				spentTypeHash.each{|key, value| spentTypes << key.to_s() + ',' +  value.to_s()  + "\n" }
				render(json: spentTypes)
			}
			format.json  {
				spentTypes = []
				# spentTypeHash.delete("E") if !wklogtime_helper.isChecked('wktime_enable_expense_module')
				# if !wklogtime_helper.isChecked('wktime_enable_inventory_module')
				# 	spentTypeHash.delete("M")
				# 	spentTypeHash.delete("A")
				# end
				spentTypeHash.each{|key, label| spentTypes << { value: key, label: label }}
				render(json: spentTypes)
			}
		end
	end


  # Returns the TimeEntry scope for index and report actions
  def time_entry_scope(options={})
    @query.results_scope(options)
  end

	# for mobile log list page permission
	def change_params_controller
		if params[:format] == 'json' && !User.current.admin? && params[:controller] == 'wklogmaterial' && params[:action] == 'index'
			params[:controller] = 'timelog'
		end
	end
end
