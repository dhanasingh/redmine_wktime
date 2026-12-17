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

class WkproductController < WkinventoryController

  before_action :require_login
  before_action :check_basic_perm, :only => [:index, :edit, :update, :create_reference, :destroy, :category, :update_category]

  accept_api_auth :index, :edit


	def index
		sort_init 'product_name', 'asc'
		sort_update 'product_name' => "name",
					'category' => "category_id",
					'uom' => "uom_id"

		set_filter_session
		categoryId = session[controller_name].try(:[], :category_id)
		name = session[controller_name].try(:[], :name)
		@productEntries = nil
		sqlStr = ""
		unless name.blank?
			sqlStr = "LOWER(name) like LOWER('%#{name}%')"
		end
		unless categoryId.blank?
			sqlStr = sqlStr + " AND" unless sqlStr.blank?
			sqlStr = sqlStr + " category_id = #{categoryId}"
		end
		unless sqlStr.blank?
			entries = WkProduct.where(sqlStr)
		else
			entries = WkProduct.all
		end
		entries = entries.reorder(sort_clause)
		respond_to do |format|
			format.html {
				formPagination(entries)
			}
			format.api {
				formPagination(entries)
			}
			format.csv{
				headers = {name: l(:field_name), category: l(:field_category), uom: l(:label_uom)}
				data = entries.map{|entry| {name: entry.name, category: entry&.category&.name || '', uom: entry&.uom&.short_desc || ''} }
				send_data(csv_export(headers: headers, data: data), type: "text/csv; header=present", filename: "product.csv")
			}
		end
    end

	def formPagination(entries)
		@entry_count = entries.count
        setLimitAndOffset()
		@productEntries = entries.limit(@limit).offset(@offset)
	end

	def edit
	    @productEntry = nil
	    unless params[:product_id].blank?
		   @productEntry = WkProduct.find(params[:product_id])
		   @applicableTaxes = @productEntry.taxes.map { |r| r.id }
		end
	end

	def update
		if params[:product_id].blank?
		  product = WkProduct.new
		else
		  product = WkProduct.find(params[:product_id])
		end
		product.name = params[:name]
		product.product_type = params[:product_type].blank? ? nil : params[:product_type]
		product.category_id = params[:category_id]
		product.uom_id = params[:uom_id]
		attributeGroupIds = Array(params[:attribute_group_ids]).reject(&:blank?).map(&:to_i).uniq
		attributeGroupIds = [params[:attribute_group_id].to_i] if attributeGroupIds.empty? && params[:attribute_group_id].present?
		groups = WkAttributeGroup.where(id: attributeGroupIds).to_a
		product.description = params[:description]
		product.depreciation_rate = params[:depreciation_rate].to_f/100.00
		product.ledger_id = params[:ledger_id]
		saved = false
		if groups.length == attributeGroupIds.length && groups.any?
			product.transaction do
				product.attribute_groups = groups
				saved = product.save
				raise ActiveRecord::Rollback unless saved
			end
		else
			product.errors.add(:attribute_groups, :invalid)
		end
		if saved
			unless product.id.blank?
				taxId = params[:tax_id]
				WkProductTax.where(:product_id => product.id).where.not(:tax_id => taxId).delete_all()
				unless taxId.blank?
					taxId.collect{ |id|
						istaxid = WkProductTax.where("product_id = ? and tax_id = ? ", product.id, id).count
						unless istaxid > 0
							productTax = WkProductTax.new
							productTax.product_id = product.id
							productTax.tax_id = id
							if !productTax.save()
								errorMsg = productTax.errors.full_messages.join("<br>")
							end
						end
					}
				end
			end
		end
		respond_to do |format|
			format.html {
				if saved
					redirect_to :controller => 'wkproduct',:action => 'index' , :tab => 'wkproduct'
					flash[:notice] = l(:notice_successful_update)
				else
					redirect_to :controller => 'wkproduct',:action => 'edit' , :product_id => params[:product_id], :tab => 'wkproduct'
					flash[:error] = product.errors.full_messages.join("<br>")
				end
			}
			# "Save & Add Item": save in place and open the inventory section below.
			format.js {
				@productEntry = product
				@errorMsgs = saved ? [] : product.errors.full_messages
			}
		end
    end

	def create_reference
		kind = params[:kind].to_s
		unless validateERPPermission("A_INV_PRVLG") && (kind != 'ledger' || validateERPPermission("A_ACC_PRVLG"))
			render_403
			return
		end

		name = params[:name].to_s.strip
		if name.blank? || name.length > 255
			render json: {errors: [l(:field_name) + " " + I18n.t("errors.messages.invalid")]}, status: :unprocessable_entity
			return
		end
		if params[:description].to_s.length > 255
			render json: {errors: [l(:field_description) + " " + I18n.t("errors.messages.invalid")]}, status: :unprocessable_entity
			return
		end

		case kind
		when 'category'
			record = WkProductCategory.new(name: name, description: params[:description].to_s.strip)
			label = name
		when 'uom'
			short_name = params[:short_desc].to_s.strip
			if short_name.blank? || short_name.length > 255
				render json: {errors: [l(:label_wk_leave_short_name) + " " + I18n.t("errors.messages.invalid")]}, status: :unprocessable_entity
				return
			end
			record = WkMesureUnit.new(name: name, short_desc: short_name)
			label = short_name
		when 'attribute_group'
			record = WkAttributeGroup.new(name: name, description: params[:description].to_s.strip)
			label = name
		when 'ledger'
			ledger_type = params[:ledger_type].to_s
			unless Object.new.extend(WkaccountingHelper).getLedgerTypeHash.key?(ledger_type)
				render json: {errors: [l(:field_type) + " " + I18n.t("errors.messages.invalid")]}, status: :unprocessable_entity
				return
			end
			record = WkLedger.new(name: name, ledger_type: ledger_type, owner: 'u', opening_balance: 0,
				currency: Setting.plugin_redmine_wktime['wktime_currency'])
			label = name
		when 'tax'
			rate_text = params[:rate_pct].to_s.strip
			rate = Float(rate_text, exception: false)
			if rate.nil? || !rate.finite? || rate.negative?
				render json: {errors: [l(:label_rate) + " " + I18n.t("errors.messages.invalid")]}, status: :unprocessable_entity
				return
			end
			record = WkTax.new(name: name, rate_pct: rate)
			label = name
		when 'attribute'
			product = WkProduct.find_by(id: params[:product_id])
			group = product&.attribute_groups&.find_by(id: params[:group_id])
			if group.blank?
				render json: {errors: [l(:label_variants) + " " + I18n.t("errors.messages.invalid")]}, status: :unprocessable_entity
				return
			end
			# Re-selecting an existing value is harmless; avoid duplicates within a group.
			record = group.product_attributes.where("LOWER(name) = ?", name.downcase).first
			if record
				render json: {id: record.id, label: record.name}
				return
			end
			record = group.product_attributes.build(name: name)
			label = name
		when 'brand', 'model'
			product = WkProduct.find_by(id: params[:product_id])
			if product.blank?
				render json: {errors: [l(:label_product) + " " + I18n.t("errors.messages.invalid")]}, status: :unprocessable_entity
				return
			end
			description = params[:description].to_s.strip
			if kind == 'brand'
				# Same links the Brand screen saves: the brand plus its product mapping.
				record = WkBrand.new(name: name, description: description)
				record.brand_products.build(product_id: product.id)
			else
				brand = WkBrand.find_by(id: params[:brand_id])
				if brand.blank?
					render json: {errors: [l(:label_brand) + " " + I18n.t("errors.messages.blank")]}, status: :unprocessable_entity
					return
				end
				record = WkProductModel.new(name: name, description: description, product_id: product.id, brand_id: brand.id)
			end
			label = name
		else
			render json: {errors: [I18n.t("errors.messages.invalid")]}, status: :bad_request
			return
		end

		if record.save
			render json: {id: record.id, label: label}
		else
			render json: {errors: record.errors.full_messages}, status: :unprocessable_entity
		end
	end

	def destroy
		product = WkProduct.find(params[:product_id].to_i)
		if product.destroy
			flash[:notice] = l(:notice_successful_delete)
		else
			flash[:error] = product.errors.full_messages.join("<br>")
		end
		redirect_back_or_default :action => 'index', :tab => params[:tab]
	end

	def category
		entries = WkProductCategory.all
		formPagination(entries)
	end

	def update_category
		arrId = WkProductCategory.all.pluck(:id)
		for i in 0..params[:category_id].length-1
			if params[:category_id][i].blank?
				category = WkProductCategory.new
			else
				category = WkProductCategory.find(params[:category_id][i].to_i)
				arrId.delete(params[:category_id][i].to_i)
			end
			category.name = params[:name][i]
			category.description = params[:description][i]
			category.save()
		end

		if !arrId.blank?
			WkProductCategory.where(:id => arrId).destroy_all
		end

		redirect_to :controller => 'wkproduct',:action => 'category' , :tab => 'wkproduct'
		flash[:notice] = l(:notice_successful_update)
	end

	def set_filter_session
		filters = [:category_id, :name]
		super(filters)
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