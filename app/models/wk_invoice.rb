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

require 'securerandom'

class WkInvoice < ApplicationRecord

  acts_as_customizable

  #belongs_to :account, :class_name => 'WkAccount'
  belongs_to :parent, :polymorphic => true
  belongs_to :modifier , :class_name => 'User'
  belongs_to :gl_transaction , :class_name => 'WkGlTransaction', :dependent => :destroy
  has_many :invoice_items, foreign_key: "invoice_id", class_name: "WkInvoiceItem", :dependent => :destroy
  has_many :projects, through: :invoice_items
  has_many :payment_items, foreign_key: "invoice_id", class_name: "WkPaymentItem", :dependent => :restrict_with_error
  has_one :rfq_quote, foreign_key: "quote_id", class_name: "WkRfqQuote", :dependent => :destroy
  has_one :po_quote, foreign_key: "purchase_order_id", class_name: "WkPoQuote", :dependent => :destroy
  has_one :quote_po, foreign_key: "quote_id", class_name: "WkPoQuote"
  has_one :sup_inv_po, foreign_key: "supplier_inv_id", class_name: "WkPoSupplierInvoice", :dependent => :destroy
  has_one :po_sup_inv, foreign_key: "purchase_order_id", class_name: "WkPoSupplierInvoice"
  has_many :notifications, through: "rfq_quote", :dependent => :destroy
  has_many :notifications, through: "po_quote", :dependent => :destroy
  has_many :notifications, as: :source, class_name: "WkUserNotification", :dependent => :destroy
  has_many :billing_schedules, foreign_key: "invoice_id", class_name: "WkBillingSchedule"
  has_many :wk_pg_payment_items, foreign_key: "invoice_id"

  # scope :invoices, lambda {where :invoice_type => 'I'}
  # scope :quotes, lambda {where :invoice_type => 'Q'}
  # scope :purchase_orders, lambda {where :invoice_type => 'PO'}
  # scope :supplier_invoices, lambda {where :invoice_type => 'SI'}

  has_many :purchase_orders, through: :quote_po, :dependent => :restrict_with_error
  has_many :supplier_invoices, through: :po_sup_inv, :dependent => :restrict_with_error
  # attr_protected :modifier_id

  #validates_presence_of :account_id
  validates_presence_of :parent_id, :parent_type

  before_save :increase_inv_key
  before_create :generate_public_token
  # after_create_commit :send_notification
  before_destroy :update_billing_schedule

  def generate_public_token
    return unless invoice_type == 'I'
    return unless self.class.column_names.include?('public_token')
    return if public_token.present?

    self.public_token = SecureRandom.urlsafe_base64(24)
  end

  TEMPLATE_TOKENS = {
    'invoice_number' => :invoice_number,
    'client_name'    => :client_name,
    'total_amount'   => :total_invoice_amount,
    'currency'       => :template_currency,
    'due_date'       => :end_date,
    'invoice_date'   => :invoice_date,
    'status'         => :status
  }.freeze

  def total_invoice_amount
	self.invoice_items.sum(:original_amount)
  end

  def client_name
    parent&.try(:name).to_s
  end

  def template_currency
    invoice_items.first&.original_currency.to_s
  end

  # Renders the configured invoice template by replacing {{token}} placeholders.
  # Uses deterministic string operations (no regular expressions).
  def render_template(template = nil)
    template = template.to_s
    template = Setting.plugin_redmine_wktime['wktime_invoice_template'].to_s if template.blank?
    return '' if template.blank?

    result = template.dup
    TEMPLATE_TOKENS.each do |token, method_name|
      value = public_send(method_name)
      value = format('%.2f', value.to_f) if method_name == :total_invoice_amount
      result = result.gsub("{{#{token}}}", value.to_s)
    end
    result
  end

  def total_paid_amount
	self.payment_items.current_items.sum(:original_amount)
  end

  def has_outstanding_balance?
    total_invoice_amount - total_paid_amount > 0
  end

  def increase_inv_key
	lastInvKey = WkInvoice.where(:invoice_type => invoice_type).maximum(:invoice_num_key)
	self.invoice_num_key = lastInvKey.blank? ? 1 : (lastInvKey + 1) if self.new_record?
	self.invoice_number = self.invoice_number.blank? ? self.invoice_num_key.to_s : self.invoice_number.to_s + self.invoice_num_key.to_s if self.new_record?
  end

  def self.send_notification(invoice)
    if WkNotification.notify('invoiceGenerated') && invoice.invoice_type == 'I'
      emailNotes = l(:label_invoice)+": #"+invoice.invoice_number.to_s+" "+invoice.invoice_items&.first&.original_currency.to_s+ invoice.invoice_items.sum(:original_amount).to_s+" "+l(:label_has_generated)+" "+l(:label_for)+invoice.parent&.name.to_s + "\n\n" + l(:label_redmine_administrator)
      subject = l(:label_invoice) + " " + l(:label_notification)
      userId = WkPermission.permissionUser('M_BILL').uniq
      WkNotification.notification(userId, emailNotes, subject, invoice, 'invoiceGenerated')
    elsif WkNotification.notify('supplierInvoiceReceived') && invoice.invoice_type == 'SI'
      emailNotes = l(:label_supplier_invoice)+": #"+invoice.invoice_number.to_s+" "+invoice.invoice_items&.first&.original_currency.to_s+ invoice.invoice_items&.sum(:original_amount).to_s+" "+l(:label_has_generated)+" "+l(:label_for)+invoice.parent&.name.to_s + "\n\n" + l(:label_redmine_administrator)
      userId = (WkPermission.permissionUser('B_PUR_PRVLG') + WkPermission.permissionUser('A_PUR_PRVLG')).uniq
      subject = l(:label_supplier_invoice) + " " + l(:label_notification)
      WkNotification.notification(userId, emailNotes, subject, invoice, 'supplierInvoiceReceived')
    end
  end

  def update_billing_schedule
		self.billing_schedules.update(:invoice_id => nil) if self.billing_schedules.present?
  end

  scope :get_invoice_numbers, ->(type, id, invoice_type){
    self.where(invoice_type: invoice_type, parent_type: type,  parent_id: id).where.not(status: 'd')
  }

  scope :filterInvItems, ->(invoice){
    invoice.invoice_items.where("item_type NOT IN ('t','r')")
   }

  RECURRENCE_INTERVALS = %w[weekly monthly quarterly yearly].freeze

  def recurring?
    is_recurring? && RECURRENCE_INTERVALS.include?(recurrence_interval.to_s)
  end

  def next_recurrence_date(from_date = invoice_date)
    base = from_date.presence || Date.current
    case recurrence_interval.to_s
    when 'weekly'    then base + 7
    when 'monthly'   then base >> 1
    when 'quarterly' then base >> 3
    when 'yearly'    then base >> 12
    end
  end

  # Builds (but does not save) the next period's invoice with copied items.
  def build_recurring_copy
    return nil unless recurring?

    copy = WkInvoice.new(
      parent_id: parent_id,
      parent_type: parent_type,
      invoice_type: invoice_type,
      status: 'o',
      start_date: next_recurrence_date,
      end_date: end_date.present? ? (end_date >> 1) : nil,
      description: description,
      is_recurring: true,
      recurrence_interval: recurrence_interval
    )
    invoice_items.each do |item|
      copy.invoice_items.build(item.attributes.except('id', 'invoice_id', 'created_at', 'updated_at'))
    end
    copy
  end

end
