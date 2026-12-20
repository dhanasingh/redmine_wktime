require_relative 'crm_test_helper'

class CrmRecentViewModelTest < CrmTestCase
  test 'recording a view twice keeps one row with the newer time' do
    contact = create_crm_contact('Recent', 'One')
    first = WkCrmRecentView.record(@admin, contact, Time.current - 3600)
    second = WkCrmRecentView.record(@admin, contact, Time.current)
    assert_equal 1, WkCrmRecentView.where(:user_id => @admin.id, :viewable_id => contact.id).count
    assert_equal first.id, second.id
    assert_in_delta Time.current.to_f, second.reload.viewed_at.to_f, 5
  end

  test 'recording ignores a nil user, a nil record and a foreign type' do
    contact = create_crm_contact('Recent', 'Two')
    assert_nil WkCrmRecentView.record(nil, contact)
    assert_nil WkCrmRecentView.record(@admin, nil)
    assert_nil WkCrmRecentView.record(@admin, @admin)
    assert_equal 0, WkCrmRecentView.count
  end

  test 'for_user returns the newest views first and honours the limit' do
    other = create_crm_contact('Recent', 'Other')
    contact = create_crm_contact('Recent', 'Three')
    WkCrmRecentView.record(@admin, contact, Time.current - 7200)
    WkCrmRecentView.record(@admin, other, Time.current)
    views = WkCrmRecentView.for_user(@admin)
    assert_equal [other.id, contact.id], views.map(&:viewable_id)
    assert_equal 1, WkCrmRecentView.for_user(@admin, 1).size
  end
end

class CrmRecentViewPagesTest < WktimePagesTestCase
  setup do
    ensure_builtin_groups
    @reader = sign_in(create_test_user('crm_recent_reader'))
    grant_erp_permission(@reader, 'B_CRM_PRVLG', 'CRM')
    @contact = WkCrmContact.new(:first_name => 'Recent', :last_name => 'Page', :contact_type => 'C',
                                :assigned_user_id => @reader.id)
    @contact.save(:validate => false)
  end

  test 'opening the contact page records the view' do
    assert_difference 'WkCrmRecentView.count', 1 do
      get '/wkcrmcontact/edit', :params => { :contact_id => @contact.id }
    end
    assert_response :success
    view = WkCrmRecentView.order(:id).last
    assert_equal @reader.id, view.user_id
    assert_equal @contact.id, view.viewable_id
    assert_equal 'WkCrmContact', view.viewable_type
  end

  test 'opening the same record twice keeps a single view row' do
    get '/wkcrmcontact/edit', :params => { :contact_id => @contact.id }
    assert_no_difference 'WkCrmRecentView.count' do
      get '/wkcrmcontact/edit', :params => { :contact_id => @contact.id }
    end
  end

  test 'the recently viewed page lists the record' do
    get '/wkcrmcontact/edit', :params => { :contact_id => @contact.id }
    get '/wkcrmrecentviews'
    assert_response :success
    assert_includes response.body, 'Recent Page'
    assert_includes response.body, 'wk-crm-recent'
  end

  test 'another user does not see my views' do
    get '/wkcrmcontact/edit', :params => { :contact_id => @contact.id }
    other = sign_in(create_test_user('crm_recent_other'))
    grant_erp_permission(other, 'B_CRM_PRVLG', 'CRM')
    get '/wkcrmrecentviews'
    assert_response :success
    assert_not_includes response.body, 'Recent Page'
  end

  test 'a user without a CRM permission cannot open the page' do
    sign_in(create_test_user('crm_recent_outsider'))
    get '/wkcrmrecentviews'
    assert_response :forbidden
  end
end
