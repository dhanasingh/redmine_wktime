require_relative 'crm_test_helper'

class CrmPagesTest < WktimePagesTestCase
  setup do
    ensure_builtin_groups
    @reader = sign_in(create_test_user('crm_page_reader'))
    grant_erp_permission(@reader, 'B_CRM_PRVLG', 'CRM')
    @lead = WkLead.new(:contact_id => create_crm_contact('Page', 'Lead').id, :status => 'L',
                       :created_by_user_id => @reader.id)
    @lead.save(:validate => false)
  end

  def create_crm_contact(first_name, last_name)
    contact = WkCrmContact.new(:first_name => first_name, :last_name => last_name, :contact_type => 'C',
                               :assigned_user_id => @reader.id)
    contact.save(:validate => false)
    contact
  end

  # ---------- notes ----------

  test 'a note posted from the lead page is shown on the lead page' do
    post '/wkcrmnotes', :params => { :noteable_type => 'WkLead', :noteable_id => @lead.id, :note => 'Called about renewal' }
    assert_response :redirect
    get "/wklead/edit", :params => { :lead_id => @lead.id }
    assert_response :success
    assert_includes response.body, 'Called about renewal'
  end

  test 'a private note is shown to its author' do
    post '/wkcrmnotes', :params => { :noteable_type => 'WkLead', :noteable_id => @lead.id,
                                     :note => 'Internal only', :is_private => '1' }
    assert_response :redirect
    get "/wklead/edit", :params => { :lead_id => @lead.id }
    assert_includes response.body, 'Internal only'
  end

  test 'a user without a CRM permission cannot post a note' do
    sign_in(create_test_user('crm_page_outsider'))
    assert_no_difference 'WkCrmNote.count' do
      post '/wkcrmnotes', :params => { :noteable_type => 'WkLead', :noteable_id => @lead.id, :note => 'nope' }
    end
    assert_response :forbidden
  end

  test 'a note can be deleted by its author' do
    post '/wkcrmnotes', :params => { :noteable_type => 'WkLead', :noteable_id => @lead.id, :note => 'to delete' }
    note = WkCrmNote.order(:id).last
    assert_difference 'WkCrmNote.count', -1 do
      delete "/wkcrmnotes/#{note.id}"
    end
    assert_response :redirect
  end

  test 'another user cannot delete a note without the CRM admin permission' do
    post '/wkcrmnotes', :params => { :noteable_type => 'WkLead', :noteable_id => @lead.id, :note => 'keep me' }
    note = WkCrmNote.order(:id).last
    sign_in(create_test_user('crm_page_reader2'))
    grant_erp_permission(User.current, 'B_CRM_PRVLG', 'CRM')
    assert_no_difference 'WkCrmNote.count' do
      delete "/wkcrmnotes/#{note.id}"
    end
    assert_response :forbidden
  end

  # ---------- contact <-> issue ----------

  test 'an issue linked from the contact page is listed there' do
    # an administrator sees every issue; the visibility rule itself is covered
    # by the model test
    admin = sign_in(create_test_user('crm_issue_admin', true))
    grant_erp_permission(admin, 'B_CRM_PRVLG', 'CRM')
    project = ensure_issue_fixtures
    ticket = Issue.new(:project => project, :tracker => @tracker, :author => admin,
                       :subject => 'Linked from contact', :status => @issue_status, :priority => @priority)
    save_ignoring_fts(ticket)
    contact = WkCrmContact.new(:first_name => 'Issue', :last_name => 'Contact', :contact_type => 'C',
                               :assigned_user_id => admin.id)
    contact.save(:validate => false)

    post '/wkcrmcontactissues', :params => { :contact_id => contact.id, :issue_id => ticket.id }
    assert_response :redirect
    get "/wkcrmcontact/edit", :params => { :contact_id => contact.id }
    assert_response :success
    assert_includes response.body, 'Linked from contact'
  end

  test 'an unknown issue number is rejected with a message' do
    contact = create_crm_contact('Bad', 'Issue')
    assert_no_difference 'WkCrmContactIssue.count' do
      post '/wkcrmcontactissues', :params => { :contact_id => contact.id, :issue_id => 999_999 }
    end
    assert_response :redirect
  end

  # ---------- saved filters ----------

  test 'a saved filter can be created and applied back to the list' do
    get '/wklead', :params => { :lead_name => 'acme', :searchlist => 'wklead' }
    assert_response :success
    post '/wkcrmqueries', :params => { :target => 'wklead', :name => 'Acme leads' }
    assert_response :redirect
    query = WkCrmQuery.find_by(:name => 'Acme leads')
    assert_not_nil query
    assert_equal 'acme', query.filters_hash['lead_name']

    get "/wkcrmqueries/#{query.id}/apply"
    assert_response :redirect
    assert_equal 'acme', session['wklead']['lead_name']
  end

  test 'the saved filter appears in the list toolbar' do
    WkCrmQuery.save_filters(@reader.id, 'wklead', 'Visible filter', { 'lead_name' => 'x' }, false)
    get '/wklead'
    assert_response :success
    assert_includes response.body, 'Visible filter'
  end

  test 'a filter name is required' do
    assert_no_difference 'WkCrmQuery.count' do
      post '/wkcrmqueries', :params => { :target => 'wklead', :name => '  ' }
    end
    assert_response :redirect
  end

  test 'another user cannot apply a private filter' do
    query = WkCrmQuery.save_filters(@lead.created_by_user_id, 'wklead', 'Private filter', {}, false)
    sign_in(create_test_user('crm_query_outsider'))
    get "/wkcrmqueries/#{query.id}/apply"
    assert_response :forbidden
  end

  # ---------- duplicates ----------

  test 'the duplicates page lists contacts that share a name' do
    create_crm_contact('Dup', 'Name')
    create_crm_contact('dup', 'name')
    get '/wkcrmduplicates'
    assert_response :success
    assert_includes response.body, 'Duplicate contacts'
  end

  test 'a CRM admin merges a duplicate contact' do
    admin = sign_in(create_test_user('crm_page_admin'))
    grant_erp_permission(admin, 'A_CRM_PRVLG', 'CRM')
    survivor = create_crm_contact('Merge', 'Survivor')
    duplicate = create_crm_contact('Merge', 'Survivor')
    post '/wkcrmduplicates/merge', :params => { :kind => 'contact', :survivor_id => survivor.id,
                                                 :duplicate_id => duplicate.id }
    assert_response :redirect
    assert_nil WkCrmContact.find_by(:id => duplicate.id)
    assert_not_nil WkCrmContact.find_by(:id => survivor.id)
  end

  test 'a plain CRM reader cannot merge duplicates' do
    survivor = create_crm_contact('NoMerge', 'Survivor')
    duplicate = create_crm_contact('NoMerge', 'Survivor')
    post '/wkcrmduplicates/merge', :params => { :kind => 'contact', :survivor_id => survivor.id,
                                                 :duplicate_id => duplicate.id }
    assert_response :forbidden
    assert_not_nil WkCrmContact.find_by(:id => duplicate.id)
  end
end
