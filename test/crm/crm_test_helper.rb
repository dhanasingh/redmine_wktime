require_relative '../wktime_test_helper'

# CRM test base. Redmine's own functional tests need mocha (not in this
# bundle), so the CRM suite runs on the shared WktimeTestCase and builds its
# own records.
class CrmTestCase < WktimeTestCase
  setup do
    @contact = create_crm_contact('Crm', 'Tester')
  end

  # ERPmine CRM permissions
  def grant_crm_permission(user, short_name = 'B_CRM_PRVLG')
    grant_erp_permission(user, short_name, 'CRM')
  end

  def create_crm_account(name = 'Crm Account')
    save_crm(WkAccount.new(:name => name, :account_type => 'A', :assigned_user_id => @admin.id))
  end

  def create_crm_contact(first_name = 'Crm', last_name = 'Person', account = nil, contact_type = 'C')
    save_crm(WkCrmContact.new(:first_name => first_name, :last_name => last_name, :contact_type => contact_type,
                              :account_id => account&.id, :assigned_user_id => @admin.id))
  end

  def create_crm_lead(contact = nil)
    contact ||= create_crm_contact('Lead', 'Person')
    save_crm(WkLead.new(:contact_id => contact.id, :status => 'L', :created_by_user_id => @admin.id,
                        :updated_by_user_id => @admin.id))
  end

  def create_crm_opportunity(name = 'Crm Opportunity', account = nil)
    account ||= create_crm_account('Opportunity Account')
    save_crm(WkOpportunity.new(:name => name, :amount => 1000, :currency => 'USD',
                               :close_date => Date.new(2026, 12, 31),
                               :parent_type => 'WkAccount', :parent_id => account.id,
                               :assigned_user_id => @admin.id, :created_by_user_id => @admin.id))
  end

  # CRM rows carry location/format validations that are not what a test is
  # about, so fixtures are stored without validation.
  def save_crm(record)
    record.save(:validate => false)
    record
  end
end
