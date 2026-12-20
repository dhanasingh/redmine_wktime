require_relative 'crm_test_helper'

class CrmQueriesTest < CrmTestCase
  test 'a filter is saved with the session hash of the list' do
    query = WkCrmQuery.save_filters(@admin.id, 'wklead', 'My leads', { 'lead_name' => 'acme', 'status' => 'O' }, false)
    assert query.persisted?
    assert_equal({ 'lead_name' => 'acme', 'status' => 'O' }, query.filters_hash)
    refute query.is_shared
  end

  test 'a filter name is unique per user and list' do
    WkCrmQuery.save_filters(@admin.id, 'wklead', 'Same name', { 'lead_name' => 'a' }, false)
    duplicate = WkCrmQuery.new(:user_id => @admin.id, :target => 'wklead', :name => 'Same name')
    refute duplicate.valid?
  end

  test 'the target must be a CRM list' do
    bad = WkCrmQuery.new(:user_id => @admin.id, :target => 'wktime', :name => 'x')
    refute bad.valid?
  end

  test 'a private filter is only visible to its owner, a shared one to every CRM reader' do
    other = create_test_user('crm_query_other')
    mine = WkCrmQuery.save_filters(@admin.id, 'wkcrmcontact', 'Mine', { 'contactname' => 'x' }, false)
    shared = WkCrmQuery.save_filters(@admin.id, 'wkcrmcontact', 'Shared', {}, true)
    visible = WkCrmQuery.for_target('wkcrmcontact').visible_to(other).to_a
    assert_not_includes visible.map(&:id), mine.id
    assert_includes visible.map(&:id), shared.id
  end

  test 'a filter round trips an empty hash' do
    query = WkCrmQuery.save_filters(@admin.id, 'wkopportunity', 'Empty', nil, false)
    assert_equal({}, query.filters_hash)
  end

  test 'a broken filters payload reads as an empty filter instead of raising' do
    query = WkCrmQuery.new(:user_id => @admin.id, :target => 'wklead', :name => 'Broken', :filters => 'not json')
    assert_equal({}, query.filters_hash)
  end
end
