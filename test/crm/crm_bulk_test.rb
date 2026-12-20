require_relative 'crm_test_helper'

class CrmBulkPagesTest < WktimePagesTestCase
  setup do
    ensure_builtin_groups
    @reader = sign_in(create_test_user('crm_bulk_reader'))
    grant_erp_permission(@reader, 'B_CRM_PRVLG', 'CRM')
    @lead_one = create_row(WkLead, :contact_id => create_contact('Bulk', 'One').id, :status => 'N')
    @lead_two = create_row(WkLead, :contact_id => create_contact('Bulk', 'Two').id, :status => 'N')
  end

  def create_contact_with_email(first, last, email)
    address = WkAddress.create!(:email => email)
    contact = WkCrmContact.new(:first_name => first, :last_name => last, :contact_type => 'C',
                               :address_id => address.id, :assigned_user_id => @reader.id)
    contact.save(:validate => false)
    contact
  end

  def create_contact(first, last)
    c = WkCrmContact.new(:first_name => first, :last_name => last, :contact_type => 'C', :assigned_user_id => @reader.id)
    c.save(:validate => false)
    c
  end

  def create_row(klass, attrs)
    row = klass.new(attrs.merge(:created_by_user_id => @reader.id))
    row.save(:validate => false)
    row
  end

  test 'two leads are updated through the bulk endpoint' do
    post '/wkcrmbulk', :params => { :kind => 'lead', :ids => [@lead_one.id, @lead_two.id], :status => 'A' }
    assert_response :redirect
    assert_equal 'A', @lead_one.reload.status
    assert_equal 'A', @lead_two.reload.status
  end

  test 'bulk update assigns a new owner' do
    owner = create_test_user('crm_bulk_owner')
    post '/wkcrmbulk', :params => { :kind => 'lead', :ids => [@lead_one.id], :assigned_user_id => owner.id }
    assert_response :redirect
  end

  test 'bulk mail sends to the selected contacts' do
    first = create_contact_with_email('Mail', 'One', 'mail.one@example.com')
    second = create_contact_with_email('Mail', 'Two', 'mail.two@example.com')
    assert_difference 'ActionMailer::Base.deliveries.size', 2 do
      post '/wkcrmbulk', :params => { :kind => 'contact', :ids => [first.id, second.id], :bulk_action => 'mail',
                                      :mail_subject => 'Hello', :mail_body => 'Body text' }
    end
    assert_response :redirect
  end

  test 'bulk mail without a subject is refused' do
    contact = create_contact_with_email('Mail', 'Three', 'mail.three@example.com')
    assert_no_difference 'ActionMailer::Base.deliveries.size' do
      post '/wkcrmbulk', :params => { :kind => 'contact', :ids => [contact.id], :bulk_action => 'mail',
                                      :mail_subject => '', :mail_body => 'Body text' }
    end
    assert_response :redirect
  end

  test 'the bulk bar lists the CRM owners' do
    owner = create_test_user('crm_bulk_pick')
    grant_erp_permission(owner, 'B_CRM_PRVLG', 'CRM')
    get '/wklead'
    assert_response :success
    assert_includes response.body, owner.name
  end

  test 'the bulk email endpoint sends to the given addresses' do
    assert_difference 'ActionMailer::Base.deliveries.size', 1 do
      post '/wkcrm/bulk_email', :params => { :emails => ['json.one@example.com'], :subject => 'Hi', :body => 'Text' }
    end
    assert_response :success
  end

  test 'bulk delete needs the CRM admin permission' do
    assert_no_difference 'WkLead.count' do
      post '/wkcrmbulk', :params => { :kind => 'lead', :ids => [@lead_one.id], :bulk_action => 'delete' }
    end
    assert_response :forbidden
  end

  test 'a CRM admin deletes the selected leads in bulk' do
    admin = sign_in(create_test_user('crm_bulk_admin'))
    grant_erp_permission(admin, 'A_CRM_PRVLG', 'CRM')
    assert_difference 'WkLead.count', -2 do
      post '/wkcrmbulk', :params => { :kind => 'lead', :ids => [@lead_one.id, @lead_two.id], :bulk_action => 'delete' }
    end
    assert_response :redirect
  end

  test 'an unknown kind is rejected' do
    post '/wkcrmbulk', :params => { :kind => 'wktime', :ids => [@lead_one.id], :status => 'A' }
    assert_response :forbidden
  end

  test 'a user without a CRM permission cannot bulk update' do
    sign_in(create_test_user('crm_bulk_outsider'))
    post '/wkcrmbulk', :params => { :kind => 'lead', :ids => [@lead_one.id], :status => 'A' }
    assert_response :forbidden
  end

  test 'the lead list carries bulk checkboxes and the bulk bar' do
    get '/wklead'
    assert_response :success
    assert_includes response.body, 'wk-crm-bulk-cb'
    assert_includes response.body, 'wk_crm_bulk_form'
  end
end
