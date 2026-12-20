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

class WkCrmContact < ApplicationRecord
  include LocationScoped
  include WkCrmSearchable
  include WkCrmTaggable
  acts_as_customizable

  PHOTO_CONTENT_TYPES = %w[image/png image/jpeg image/gif].freeze
  PHOTO_MAX_SIZE = 1.megabyte

  # The photo is kept in the row (photo_data) and served by WkcrmphotosController.
  def self.photo_allowed?(content_type, size)
    PHOTO_CONTENT_TYPES.include?(content_type.to_s) && size.to_i > 0 && size.to_i <= PHOTO_MAX_SIZE
  end

  def photo?
    photo_data.present?
  end

  def attach_photo(upload)
    self.photo_file_name = File.basename(upload.original_filename.to_s)
    self.photo_content_type = upload.content_type.to_s
    self.photo_data = upload.read
    save(:validate => false)
  end

  def remove_photo
    update_columns(:photo_file_name => nil, :photo_content_type => nil, :photo_data => nil)
  end

  acts_as_event :title => Proc.new { |o| o.name },
                :description => :description,
                :url => Proc.new { |o| { :controller => 'wkcrmcontact', :action => 'edit', :id => o.id } },
                :datetime => :updated_at,
                :type => 'user'

  acts_as_searchable :columns => ['wk_crm_contacts.first_name', 'wk_crm_contacts.last_name',
                                  'wk_crm_contacts.title', 'wk_crm_contacts.department',
                                  'wk_crm_contacts.description'],
                     :date_column => 'wk_crm_contacts.updated_at',
                     :project_key => 'NULL'

  acts_as_activity_provider :type => 'wk_crm_contacts',
                            :timestamp => 'wk_crm_contacts.updated_at',
                            :author_key => :updated_by_user_id

  belongs_to :account, class_name: 'WkAccount'
  has_many :billable_projects, as: :parent, class_name: "WkAccountProject", dependent: :destroy
  belongs_to :address, class_name: 'WkAddress', dependent: :destroy
  belongs_to :assigned_user, class_name: 'User'
  has_one :lead, foreign_key: 'contact_id', class_name: 'WkLead', dependent: :destroy
  has_many :activities, as: :parent, class_name: 'WkCrmActivity', dependent: :destroy
  has_many :opportunities, as: :parent, class_name: 'WkOpportunity', dependent: :destroy
  has_many :projects, through: :billable_projects
  has_many :contracts, as: :parent, class_name: "WkContract", dependent: :destroy
  has_many :invoices, as: :parent, class_name: "WkInvoice", dependent: :restrict_with_error
  has_many :invoice_items, through: :invoices
  has_many :contacts, foreign_key: "contact_id", class_name: "WkCrmContact"
  has_many :spent_fors, as: :spent_for, class_name: 'WkSpentFor', dependent: :restrict_with_error
  has_many :crm_notes, as: :noteable, class_name: 'WkCrmNote', dependent: :destroy
  has_many :contact_issues, class_name: 'WkCrmContactIssue', foreign_key: 'contact_id', dependent: :destroy
  has_many :issues, through: :contact_issues

  # Contact pairs that look like the same person: same e-mail or same name.
  # Returns an array of contact arrays.
  def self.duplicate_groups
    groups = []
    emails = joins(:address).where.not(:wk_addresses => { :email => [nil, ''] })
                            .group('LOWER(wk_addresses.email)').having('COUNT(*) > 1')
                            .pluck('LOWER(wk_addresses.email)')
    emails.each do |email|
      rows = joins(:address).where('LOWER(wk_addresses.email) = ?', email).order(:id).to_a
      groups << rows if rows.size > 1
    end
    names = group('LOWER(first_name)', 'LOWER(last_name)').having('COUNT(*) > 1')
              .pluck('LOWER(first_name)', 'LOWER(last_name)')
    names.each do |first_name, last_name|
      rows = where('LOWER(first_name) = ? AND LOWER(last_name) = ?', first_name, last_name).order(:id).to_a
      next if rows.size < 2
      next if groups.any? { |group_rows| group_rows.map(&:id).sort == rows.map(&:id).sort }
      groups << rows
    end
    groups
  end

  # Moves everything the duplicate owns onto the survivor and deletes it.
  def self.merge_into(survivor, duplicate)
    raise ArgumentError, 'cannot merge a contact into itself' if survivor.id == duplicate.id
    transaction do
      WkCrmActivity.where(:parent_type => 'WkCrmContact', :parent_id => duplicate.id)
                   .update_all(:parent_id => survivor.id)
      WkOpportunity.where(:parent_type => 'WkCrmContact', :parent_id => duplicate.id)
                   .update_all(:parent_id => survivor.id)
      WkCrmNote.where(:noteable_type => 'WkCrmContact', :noteable_id => duplicate.id)
               .update_all(:noteable_id => survivor.id)
      linked = WkCrmContactIssue.where(:contact_id => survivor.id).pluck(:issue_id)
      WkCrmContactIssue.where(:contact_id => duplicate.id, :issue_id => linked).delete_all if linked.any?
      WkCrmContactIssue.where(:contact_id => duplicate.id).update_all(:contact_id => survivor.id)
      WkCrmContact.where(:contact_id => duplicate.id).update_all(:contact_id => survivor.id)
      WkInvoice.where(:parent_type => 'WkCrmContact', :parent_id => duplicate.id)
               .update_all(:parent_id => survivor.id)
      WkContract.where(:parent_type => 'WkCrmContact', :parent_id => duplicate.id)
                .update_all(:parent_id => survivor.id)
      WkSpentFor.where(:spent_for_type => 'WkCrmContact', :spent_for_id => duplicate.id)
                .update_all(:spent_for_id => survivor.id)
      if survivor.lead.blank?
        WkLead.where(:contact_id => duplicate.id).update_all(:contact_id => survivor.id)
      end
      duplicate.destroy
    end
    survivor
  end
  belongs_to :location, class_name: 'WkLocation'
  has_one :wkuser, as: :source, class_name: "WkUser", dependent: :restrict_with_error

  validates_presence_of :last_name
  # CRM/lead contacts ('C') must have a location. Supplier contacts ('SC') and
  # referral contacts ('IC') have no location field, so they're exempt.
  validates :location_id, presence: true, if: -> { contact_type == 'C' }
   # Different ways of displaying/sorting users
  NAME_FORMATS = {
    firstname_lastname: {
        string: '#{first_name} #{last_name}',
        order: %w(first_name last_name id),
        setting_order: 1
      },
    firstname_lastinitial: {
        string: '#{first_name} #{last_name.to_s.chars.first}.',
        order: %w(first_name last_name id),
        setting_order: 2
      },
    firstinitial_lastname: {
        string: '#{first_name.to_s.gsub(/(([[:alpha:]])[[:alpha:]]*\.?)/, \'\2.\')} #{last_name}',
        order: %w(first_name last_name id),
        :setting_order => 2
      },
    :first_name => {
        :string => '#{first_name}',
        :order => %w(first_name id),
        :setting_order => 3
      },
    :lastname_firstname => {
        :string => '#{last_name} #{first_name}',
        :order => %w(last_name first_name id),
        :setting_order => 4
      },
    :lastnamefirstname => {
        :string => '#{last_name}#{first_name}',
        :order => %w(last_name first_name id),
        :setting_order => 5
      },
    :lastname_comma_firstname => {
        :string => '#{last_name}, #{first_name}',
        :order => %w(last_name first_name id),
        :setting_order => 6
      },
    :last_name => {
        :string => '#{last_name}',
        :order => %w(last_name id),
        :setting_order => 7
      },
    :username => {
        :string => '#{login}',
        :order => %w(login id),
        :setting_order => 8
      },
  }

  # One formatter per NAME_FORMATS key: the format strings above are the
  # reference, these lambdas evaluate them without eval.
  NAME_FORMATTERS = {
    :firstname_lastname => ->(c) { "#{c.first_name} #{c.last_name}" },
    :firstname_lastinitial => ->(c) { "#{c.first_name} #{c.last_name.to_s.chars.first}." },
    :firstinitial_lastname => ->(c) { "#{c.first_name.to_s.gsub(/(([[:alpha:]])[[:alpha:]]*\.?)/, '\2.')} #{c.last_name}" },
    :first_name => ->(c) { "#{c.first_name}" },
    :lastname_firstname => ->(c) { "#{c.last_name} #{c.first_name}" },
    :lastnamefirstname => ->(c) { "#{c.last_name}#{c.first_name}" },
    :lastname_comma_firstname => ->(c) { "#{c.last_name}, #{c.first_name}" },
    :last_name => ->(c) { "#{c.last_name}" },
    :username => ->(c) { "#{c.login}" }
  }.freeze

  # Return user's full name for display
  def name(formatter = nil)
    key = NAME_FORMATS.key?(formatter) ? formatter : :firstname_lastname
    formatter_lambda = NAME_FORMATTERS[key]
    if formatter
      formatter_lambda.call(self)
    else
      @name ||= formatter_lambda.call(self)
    end
  end

  # Returns contact's contracts for the given project
  # or nil if the contact do not have contract
  def contract(project, invEndDate)
    contract = nil
    if project.present?
      contract = self.get_contract(project.id, invEndDate)
      if contract.blank?
        #parent Project ids
        projectID = Project.active.where("lft < #{project.lft} AND rgt > #{project.rgt}").order(lft: "desc").pluck(:id)
        projectID.each do |id|
          break if contract.present?
          contract = self.get_contract(id, invEndDate)
        end
      end
    end
    contract
  end

  def get_contract(projectId, invEndDate)
    wkcontracts = contracts.where(project_id: projectId).order(start_date: "desc")
    contract = wkcontracts.where("start_date < ? AND (end_date IS NULL OR end_date > ?)", invEndDate, invEndDate).first
    contract = wkcontracts.first if contract.blank?
    contract
  end

  def self.name_formatter(formatter = nil)
    NAME_FORMATS[formatter] || NAME_FORMATS[:firstname_lastname]
  end

  def self.total_invoice_payable_for(parent_type, parent_id, invoice_type)
    parent = parent_type.constantize.find_by(id: parent_id)
    return { amount: 0.0, currency: "" } unless parent.present?

    invoice_ids = WkInvoice.where(parent: parent, invoice_type: invoice_type).pluck(:id)
    return { amount: 0.0, currency: "" } unless invoice_ids.present?
    total_invoiced = WkInvoiceItem.where(invoice_id: invoice_ids).sum(:amount)
    total_paid     = WkPaymentItem.where(invoice_id: invoice_ids, is_deleted: false).sum(:amount)
    currency       = WkInvoiceItem.where(invoice_id: invoice_ids).limit(1).pick(:currency) || ""

    { amount: total_invoiced - total_paid, currency: currency }
  end

  def has_billable_projects?
    billable_projects.exists?
  end
end
