require_relative 'crm_test_helper'

class CrmReminderModelTest < CrmTestCase
  def reminder_activity(name, on_date, done = false)
    save_crm(WkCrmActivity.new(:name => name, :start_date => Time.current, :activity_type => 'C', :status => 'NS',
                               :assigned_user_id => @admin.id, :created_by_user_id => @admin.id,
                               :parent_type => 'WkCrmContact', :parent_id => @contact.id,
                               :reminder_on => on_date, :reminder_done => done))
  end

  test 'the due scope returns reminders on or before today that are open' do
    past = reminder_activity('Due call', Date.current - 1)
    today = reminder_activity('Today call', Date.current)
    future = reminder_activity('Future call', Date.current + 5)
    done = reminder_activity('Done call', Date.current - 2, true)
    ids = WkCrmActivity.reminders_due(Date.current).pluck(:id)
    assert_includes ids, past.id
    assert_includes ids, today.id
    assert_not_includes ids, future.id
    assert_not_includes ids, done.id
  end

  test 'the upcoming scope returns open reminders inside the range only' do
    soon = reminder_activity('Soon call', Date.current + 3)
    later = reminder_activity('Later call', Date.current + 40)
    done = reminder_activity('Done soon call', Date.current + 3, true)
    ids = WkCrmActivity.reminders_upcoming(Date.current + 1, Date.current + 30).pluck(:id)
    assert_includes ids, soon.id
    assert_not_includes ids, later.id
    assert_not_includes ids, done.id
  end

  test 'reminder_due? reports the reminder state' do
    assert reminder_activity('Past call', Date.current - 1).reminder_due?
    assert_not reminder_activity('Done call', Date.current - 1, true).reminder_due?
    assert_not reminder_activity('Future call', Date.current + 2).reminder_due?
    no_reminder = save_crm(WkCrmActivity.new(:name => 'No reminder', :start_date => Time.current,
                                             :activity_type => 'C', :status => 'NS', :assigned_user_id => @admin.id,
                                             :created_by_user_id => @admin.id))
    assert_not no_reminder.reminder_due?
  end
end

class CrmReminderPagesTest < WktimePagesTestCase
  setup do
    ensure_builtin_groups
    @reader = sign_in(create_test_user('crm_rem_reader'))
    grant_erp_permission(@reader, 'B_CRM_PRVLG', 'CRM')
    @contact = new_contact
    @due = new_activity('Follow up call', Date.current - 1)
    @upcoming = new_activity('Demo meeting', Date.current + 4)
  end

  def new_contact
    contact = WkCrmContact.new(:first_name => 'Rem', :last_name => 'Person', :contact_type => 'C',
                               :assigned_user_id => @reader.id)
    contact.save(:validate => false)
    contact
  end

  def new_activity(name, on_date, done = false)
    activity = WkCrmActivity.new(:name => name, :start_date => Time.current, :activity_type => 'C', :status => 'NS',
                                 :assigned_user_id => @reader.id, :created_by_user_id => @reader.id,
                                 :parent_type => 'WkCrmContact', :parent_id => @contact.id,
                                 :reminder_on => on_date, :reminder_done => done)
    activity.save(:validate => false)
    activity
  end

  test 'the reminders page lists due and upcoming activities' do
    get '/wkcrmreminders'
    assert_response :success
    assert_includes response.body, 'Follow up call'
    assert_includes response.body, 'Demo meeting'
  end

  test 'the CRM tab bar links to the reminders and import pages' do
    previous = Setting.plugin_redmine_wktime
    Setting.plugin_redmine_wktime = (previous || {}).merge('wktime_navigation_layout' => 'top')
    get '/wkcrmreminders'
    assert_response :success
    assert_includes response.body, 'crmremindersUrl'
    assert_includes response.body, 'crmimportUrl'
    assert_includes response.body, 'tab-wkcrmimport'
  ensure
    Setting.plugin_redmine_wktime = previous || {}
  end

  test 'marking a reminder done clears it from the due list' do
    post "/wkcrmreminders/#{@due.id}/done"
    assert_response :redirect
    assert @due.reload.reminder_done
    get '/wkcrmreminders'
    assert_response :success
    assert_not_includes response.body, 'Follow up call'
  end

  test 'marking an unknown reminder is rejected' do
    post '/wkcrmreminders/999999999/done'
    assert_response :forbidden
  end

  test 'a user without a CRM permission cannot open reminders' do
    sign_in(create_test_user('crm_rem_outsider'))
    get '/wkcrmreminders'
    assert_response :forbidden
  end

  test 'the activity form saves the reminder date' do
    post '/wkcrmactivity/update', :params => {
      :crm_activity_id => @upcoming.id, :activity_subject => 'Demo meeting', :activity_type => 'C', :activity_status => 'NS',
      :activity_start_date => '2026-12-19', :start_hour => '10', :start_min => '00',
      :assigned_user_id => @reader.id, :activity_reminder_on => '2026-12-24'
    }
    assert_response :redirect
    assert_equal Date.new(2026, 12, 24), @upcoming.reload.reminder_on
  end

  test 'changing the reminder date reopens a done reminder' do
    @due.update_columns(:reminder_done => true)
    post '/wkcrmactivity/update', :params => {
      :crm_activity_id => @due.id, :activity_subject => 'Follow up call', :activity_type => 'C', :activity_status => 'NS',
      :activity_start_date => '2026-12-19', :start_hour => '10', :start_min => '00',
      :assigned_user_id => @reader.id, :activity_reminder_on => '2026-12-23'
    }
    assert_response :redirect
    @due.reload
    assert_equal Date.new(2026, 12, 23), @due.reminder_on
    assert_equal false, @due.reminder_done
  end
end
