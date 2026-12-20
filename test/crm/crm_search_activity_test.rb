require_relative 'crm_test_helper'

class CrmSearchActivityTest < CrmTestCase
  test 'a CRM reader finds a contact through search' do
    reader = create_test_user('crm_reader')
    grant_crm_permission(reader, 'B_CRM_PRVLG')
    found = WkCrmContact.search_results('Tester', reader)
    assert_includes found.map(&:id), @contact.id
  end

  test 'a user without a CRM permission finds nothing' do
    outsider = create_test_user('crm_outsider')
    assert_empty WkCrmContact.search_results('Tester', outsider)
    assert_empty WkAccount.search_results('Crm', outsider)
  end

  test 'a user with the CRM admin permission finds records too' do
    admin = create_test_user('crm_admin_reader')
    grant_crm_permission(admin, 'A_CRM_PRVLG')
    assert_includes WkCrmContact.search_results('Tester', admin).map(&:id), @contact.id
  end

  test 'the CRM entities are registered as search types' do
    %w[wk_crm_contacts wk_accounts wk_leads wk_opportunities].each do |scope|
      assert_includes Redmine::Search.available_search_types, scope
    end
  end

  test 'searching a contact by its first name works' do
    reader = create_test_user('crm_reader2')
    grant_crm_permission(reader, 'B_CRM_PRVLG')
    assert_includes WkCrmContact.search_results('Crm', reader).map(&:id), @contact.id
  end

  test 'an opportunity is found by its name and links to its edit page' do
    reader = create_test_user('crm_reader3')
    grant_crm_permission(reader, 'B_CRM_PRVLG')
    opportunity = create_crm_opportunity('Big Renewal Deal')
    found = WkOpportunity.search_results('Renewal', reader)
    assert_includes found.map(&:id), opportunity.id
    assert_equal({ :controller => 'wkopportunity', :action => 'edit', :id => opportunity.id },
                 found.first.event_url)
    assert_equal 'Big Renewal Deal', found.first.event_title
  end

  test 'a lead is found through its contact name' do
    reader = create_test_user('crm_reader4')
    grant_crm_permission(reader, 'B_CRM_PRVLG')
    lead = create_crm_lead(create_crm_contact('Zebulon', 'Leadman'))
    found = WkLead.search_results('Zebulon', reader)
    assert_includes found.map(&:id), lead.id
  end

  test 'the CRM entities provide activity events' do
    %w[wk_crm_contacts wk_accounts wk_leads wk_opportunities].each do |type|
      assert_includes Redmine::Activity.available_event_types, type
    end
  end

  test 'a CRM reader sees the recent contact in the activity feed' do
    reader = create_test_user('crm_activity_reader')
    grant_crm_permission(reader, 'B_CRM_PRVLG')
    events = WkCrmContact.find_events('wk_crm_contacts', reader, Time.current - 1.day, Time.current + 1.day, {})
    assert_includes events.map(&:id), @contact.id
  end

  test 'the activity feed hides CRM records from a user without a CRM permission' do
    outsider = create_test_user('crm_activity_outsider')
    events = WkCrmContact.find_events('wk_crm_contacts', outsider, Time.current - 1.day, Time.current + 1.day, {})
    assert_empty events
  end

  test 'the lead name filter is not injectable' do
    lead = create_crm_lead(create_crm_contact('Bobby', 'Tables', nil, 'IC'))
    # a quote in the filter used to break out of the LIKE string
    assert_nothing_raised do
      assert_empty WkLead.referrals(true).filter_name("' OR 1=1 --").to_a
    end
    assert_includes WkLead.referrals(true).filter_name('bobby').map(&:id), lead.id
  end

  test 'the opportunity dropdown lists the newest opportunities with a blank entry' do
    older = create_crm_opportunity('Older Deal')
    newer = create_crm_opportunity('Newer Deal')
    older.update_columns(:updated_at => 2.days.ago)
    newer.update_columns(:updated_at => Time.current)
    helper = Object.new.extend(WkcrmHelper)
    options = helper.relatedValues('WkOpportunity', nil, nil, true, false, false)
    assert_equal ['', ''], options.first
    values = options[1..].map(&:last)
    assert_includes values, older.id
    assert_includes values, newer.id
    assert_operator values.index(newer.id), :<, values.index(older.id)
  end

  test 'the lead name filter matches a name that contains an apostrophe' do
    lead = create_crm_lead(create_crm_contact("D'Arcy", 'Leader', nil, 'IC'))
    found = WkLead.referrals(true).filter_name("d'arcy").to_a
    assert_includes found.map(&:id), lead.id
  end
end
