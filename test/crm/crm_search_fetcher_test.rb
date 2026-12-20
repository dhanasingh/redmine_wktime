require_relative 'crm_test_helper'

# Runs the core search pipeline (Redmine::Search::Fetcher) for the CRM types.
# The request level search page is not asserted here because the installed
# full text search plugin answers it through Groonga, which the test database
# does not have.
class CrmSearchFetcherTest < CrmTestCase
  test 'the search fetcher returns CRM contacts for a permitted reader' do
    reader = create_test_user('crm_fetcher_reader')
    grant_crm_permission(reader, 'B_CRM_PRVLG')
    contact = create_crm_contact('Quentin', 'Finder')

    # the fetcher resolves visibility against User.current, as it does in a request
    User.current = reader
    fetcher = Redmine::Search::Fetcher.new('Quentin', reader, ['wk_crm_contacts'], nil, {})
    results = fetcher.results(0, 10)
    assert_includes results.map(&:id), contact.id
  end

  test 'the search fetcher returns nothing for a user without a CRM permission' do
    outsider = create_test_user('crm_fetcher_outsider')
    create_crm_contact('Quentin', 'Hidden')

    User.current = outsider
    fetcher = Redmine::Search::Fetcher.new('Quentin', outsider, ['wk_crm_contacts'], nil, {})
    assert_empty fetcher.results(0, 10)
  end

  test 'a search result knows its title and edit url' do
    reader = create_test_user('crm_fetcher_reader2')
    grant_crm_permission(reader, 'B_CRM_PRVLG')
    account = create_crm_account('Fetcher Account Ltd')

    User.current = reader
    fetcher = Redmine::Search::Fetcher.new('Fetcher', reader, ['wk_accounts'], nil, {})
    result = fetcher.results(0, 10).detect { |r| r.id == account.id }
    assert_not_nil result
    assert_equal 'Fetcher Account Ltd', result.event_title
    assert_equal({ :controller => 'wkcrmaccount', :action => 'edit', :id => account.id }, result.event_url)
  end
end
