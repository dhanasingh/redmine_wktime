require_relative 'crm_test_helper'

class CrmTagModelTest < CrmTestCase
  test 'add_tag attaches a tag to the record' do
    contact = create_crm_contact('Tagged', 'Person')
    tagging = contact.add_tag('vip', @admin)
    assert_not_nil tagging
    assert_equal ['vip'], contact.reload.tag_names
    assert_equal @admin.id, tagging.created_by_user_id
  end

  test 'the same tag name is shared between records and records only once' do
    first = create_crm_contact('Tag', 'One')
    second = create_crm_contact('Tag', 'Two')
    first.add_tag('VIP')
    second.add_tag('vip')
    first.add_tag('VIP')
    assert_equal 1, WkCrmTag.where('LOWER(name) = ?', 'vip').count
    assert_equal 2, WkCrmTagging.count
    assert_equal 2, WkCrmTag.find_by(:name => 'VIP').crm_taggings.count
  end

  test 'a blank tag name adds nothing' do
    contact = create_crm_contact('Tag', 'Blank')
    assert_nil contact.add_tag('   ')
    assert_equal 0, contact.crm_taggings.count
  end

  test 'tagged_with returns only the records carrying the tag' do
    tagged = create_crm_contact('Tagged', 'Yes')
    untagged = create_crm_contact('Tagged', 'No')
    tagged.add_tag('hot')
    ids = WkCrmContact.tagged_with('HOT').pluck(:id)
    assert_includes ids, tagged.id
    assert_not_includes ids, untagged.id
  end
end

class CrmTagPagesTest < WktimePagesTestCase
  setup do
    ensure_builtin_groups
    @reader = sign_in(create_test_user('crm_tag_reader'))
    grant_erp_permission(@reader, 'B_CRM_PRVLG', 'CRM')
    @contact = WkCrmContact.new(:first_name => 'Tag', :last_name => 'Page', :contact_type => 'C',
                                :assigned_user_id => @reader.id)
    @contact.save(:validate => false)
  end

  test 'a tag is attached through the endpoint' do
    assert_difference 'WkCrmTagging.count', 1 do
      post '/wkcrmtags', :params => { :taggable_type => 'WkCrmContact', :taggable_id => @contact.id, :tag => 'key account' }
    end
    assert_response :redirect
    assert_equal ['key account'], @contact.reload.tag_names
  end

  test 'attaching the same tag twice keeps one tagging' do
    post '/wkcrmtags', :params => { :taggable_type => 'WkCrmContact', :taggable_id => @contact.id, :tag => 'dup' }
    assert_no_difference 'WkCrmTagging.count' do
      post '/wkcrmtags', :params => { :taggable_type => 'WkCrmContact', :taggable_id => @contact.id, :tag => 'DUP' }
    end
  end

  test 'a blank tag is refused' do
    assert_no_difference 'WkCrmTagging.count' do
      post '/wkcrmtags', :params => { :taggable_type => 'WkCrmContact', :taggable_id => @contact.id, :tag => '' }
    end
    assert_response :redirect
  end

  test 'a tagging is removed through the endpoint' do
    tagging = @contact.add_tag('removable')
    assert_difference 'WkCrmTagging.count', -1 do
      delete "/wkcrmtags/#{tagging.id}"
    end
    assert_response :redirect
    assert_equal [], @contact.reload.tag_names
  end

  test 'an unknown record type is rejected' do
    post '/wkcrmtags', :params => { :taggable_type => 'User', :taggable_id => @contact.id, :tag => 'x' }
    assert_response :forbidden
  end

  test 'the tags page lists the tags with their counts' do
    other = WkCrmContact.new(:first_name => 'Other', :last_name => 'Tagged', :contact_type => 'C',
                             :assigned_user_id => @reader.id)
    other.save(:validate => false)
    @contact.add_tag('shared')
    other.add_tag('shared')
    get '/wkcrmtags'
    assert_response :success
    assert_includes response.body, 'shared'
    assert_includes response.body, '2'
  end

  test 'only a CRM admin may delete a tag everywhere' do
    @contact.add_tag('global')
    tag = WkCrmTag.find_by(:name => 'global')
    delete "/wkcrmtags/#{tag.id}", :params => { :tag_id => tag.id }
    assert_response :forbidden
    admin = sign_in(create_test_user('crm_tag_admin'))
    grant_erp_permission(admin, 'A_CRM_PRVLG', 'CRM')
    assert_difference 'WkCrmTag.count', -1 do
      delete "/wkcrmtags/#{tag.id}", :params => { :tag_id => tag.id }
    end
    assert_equal 0, WkCrmTagging.where(:tag_id => tag.id).count
  end

  test 'a user without a CRM permission cannot tag' do
    sign_in(create_test_user('crm_tag_outsider'))
    post '/wkcrmtags', :params => { :taggable_type => 'WkCrmContact', :taggable_id => @contact.id, :tag => 'x' }
    assert_response :forbidden
    get '/wkcrmtags'
    assert_response :forbidden
  end

  test 'the contact page shows the tag panel' do
    @contact.add_tag('panel')
    get '/wkcrmcontact/edit', :params => { :contact_id => @contact.id }
    assert_response :success
    assert_includes response.body, 'wk-crm-tags'
    assert_includes response.body, 'panel'
  end
end
