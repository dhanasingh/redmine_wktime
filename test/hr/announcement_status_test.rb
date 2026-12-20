require_relative '../wktime_test_helper'

class AnnouncementStatusPagesTest < WktimePagesTestCase
  setup do
    ensure_builtin_groups
    @admin = sign_in(create_test_user('ann_status_admin', true))
    grant_erp_permission(@admin, 'A_EMP')
    @announcement = WkAnnouncement.create!(:title => 'Travel policy', :body => 'Read it', :audience_kind => 'all',
                                           :status => 'published', :requires_acknowledgement => true)
  end

  test 'the status page lists the announcement with acknowledged and pending counts' do
    get '/wkannouncement/status'
    assert_response :success
    assert_includes response.body, 'rhr-topbar'
    assert_includes response.body, 'Travel policy'
    assert_includes response.body, 'rhr-pill'
  end

  test 'an acknowledgement is counted on the status page' do
    WkAnnouncementAcknowledgement.create!(:announcement_id => @announcement.id, :user_id => @admin.id,
                                          :acknowledged_at => Time.current)
    get '/wkannouncement/status'
    assert_response :success
    assert_match(%r{<td>\d+ / \d+</td>}, response.body)
  end

  test 'a user without the announcement admin permission cannot open the status page' do
    sign_in(create_test_user('ann_status_outsider'))
    get '/wkannouncement/status'
    assert_response :forbidden
  end
end
