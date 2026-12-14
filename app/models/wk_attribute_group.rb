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

class WkAttributeGroup < ApplicationRecord

  has_many :attribute_group_values, class_name: 'WkProductAttrGroup', foreign_key: :attribute_group_id, dependent: :restrict_with_error
  has_many :products, through: :attribute_group_values, source: :product
  has_many :product_attributes, foreign_key: "group_id", class_name: "WkProductAttribute", :dependent => :destroy
end
