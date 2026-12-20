require_relative 'crm_test_helper'

class CrmDuplicatesTest < CrmTestCase
  def contact_with_email(first_name, last_name, email)
    address = WkAddress.create(:email => email)
    save_crm(WkCrmContact.new(:first_name => first_name, :last_name => last_name, :contact_type => 'C',
                              :address_id => address.id, :assigned_user_id => @admin.id))
  end

  test 'contacts sharing an e-mail form a duplicate group' do
    first = contact_with_email('Ann', 'Smith', 'ann@example.com')
    second = contact_with_email('Annie', 'Smith', 'ANN@example.com')
    groups = WkCrmContact.duplicate_groups
    group = groups.detect { |rows| rows.map(&:id).sort == [first.id, second.id].sort }
    assert_not_nil group
  end

  test 'contacts sharing a name form a duplicate group' do
    first = create_crm_contact('Bob', 'Builder')
    second = create_crm_contact('bob', 'builder')
    groups = WkCrmContact.duplicate_groups
    assert groups.any? { |rows| rows.map(&:id).sort == [first.id, second.id].sort }
  end

  test 'contacts that only share the first name are not duplicates' do
    create_crm_contact('Bob', 'Builder')
    create_crm_contact('Bob', 'Mason')
    assert_empty WkCrmContact.duplicate_groups
  end

  test 'accounts sharing a name, ignoring case, form a duplicate group' do
    first = save_crm(WkAccount.new(:name => 'Acme Ltd', :account_type => 'S'))
    second = save_crm(WkAccount.new(:name => 'ACME LTD', :account_type => 'S'))
    groups = WkAccount.duplicate_groups
    assert groups.any? { |rows| rows.map(&:id).sort == [first.id, second.id].sort }
  end

  test 'merging two contacts moves activities, opportunities, notes and links to the survivor' do
    survivor = create_crm_contact('Keep', 'Me')
    duplicate = create_crm_contact('Drop', 'Me')
    activity = WkCrmActivity.new(:name => 'Call', :parent_type => 'WkCrmContact', :parent_id => duplicate.id,
                                 :activity_type => 'C', :status => 'S', :start_date => Time.current,
                                 :assigned_user_id => @admin.id, :created_by_user_id => @admin.id)
    activity.save(:validate => false)
    opportunity = create_crm_opportunity('Merged Deal')
    opportunity.update_columns(:parent_type => 'WkCrmContact', :parent_id => duplicate.id)
    note = WkCrmNote.create!(:noteable_type => 'WkCrmContact', :noteable_id => duplicate.id,
                             :user_id => @admin.id, :note => 'moved')
    issue = Issue.new(:project => ensure_issue_fixtures, :tracker => @tracker, :author => @admin,
                      :subject => 'Merged ticket', :status => @issue_status, :priority => @priority)
    save_ignoring_fts(issue)
    WkCrmContactIssue.create(:contact_id => duplicate.id, :issue_id => issue.id)

    WkCrmContact.merge_into(survivor, duplicate)

    assert_nil WkCrmContact.find_by(:id => duplicate.id)
    assert_equal survivor.id, activity.reload.parent_id
    assert_equal survivor.id, opportunity.reload.parent_id
    assert_equal survivor.id, note.reload.noteable_id
    assert_equal survivor.id, WkCrmContactIssue.find_by(:issue_id => issue.id).contact_id
  end

  test 'merging keeps the links the survivor already had and drops the duplicate copies' do
    survivor = create_crm_contact('Keep2', 'Me')
    duplicate = create_crm_contact('Drop2', 'Me')
    issue = Issue.new(:project => ensure_issue_fixtures, :tracker => @tracker, :author => @admin,
                      :subject => 'Shared ticket', :status => @issue_status, :priority => @priority)
    save_ignoring_fts(issue)
    WkCrmContactIssue.create(:contact_id => survivor.id, :issue_id => issue.id)
    WkCrmContactIssue.create(:contact_id => duplicate.id, :issue_id => issue.id)

    WkCrmContact.merge_into(survivor, duplicate)

    assert_equal 1, WkCrmContactIssue.where(:issue_id => issue.id).count
    assert_equal survivor.id, WkCrmContactIssue.find_by(:issue_id => issue.id).contact_id
  end

  test 'merging two accounts moves the contacts and opportunities' do
    survivor = create_crm_account('Keep Corp')
    duplicate = create_crm_account('Drop Corp')
    contact = create_crm_contact('Acc', 'Person', duplicate)
    opportunity = create_crm_opportunity('Acc Deal', duplicate)

    WkAccount.merge_into(survivor, duplicate)

    assert_nil WkAccount.find_by(:id => duplicate.id)
    assert_equal survivor.id, contact.reload.account_id
    assert_equal survivor.id, opportunity.reload.parent_id
  end

  test 'an account cannot be merged into itself' do
    account = create_crm_account('Self Corp')
    assert_raises(ArgumentError) { WkAccount.merge_into(account, account) }
  end

  test 'the merge does not move a lead onto a survivor that already has one' do
    survivor = create_crm_contact('Has', 'Lead')
    duplicate = create_crm_contact('Hasnt', 'Lead')
    create_crm_lead(survivor)
    duplicate_lead = create_crm_lead(duplicate)

    WkCrmContact.merge_into(survivor, duplicate)

    assert_nil WkLead.find_by(:id => duplicate_lead.id)
    assert_not_nil survivor.reload.lead
  end
end
