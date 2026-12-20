require_relative '../wktime_test_helper'

class IssuePlannerTest < WktimePagesTestCase
  def with_plugin_settings(values)
    previous = Setting.plugin_redmine_wktime
    Setting.plugin_redmine_wktime = (previous || {}).merge(values)
    yield
  ensure
    Setting.plugin_redmine_wktime = previous || {}
  end

  # The test database carries no pgroonga partition (fts_targets_default), so
  # the full text search plugin raises from its after-commit job on any issue
  # save; production has the partition, the test harness does not.
  def without_full_text_search
    mapper = FullTextSearch::Mapper
    original = mapper.method(:after_commit)
    mapper.define_singleton_method(:after_commit) { |_record| nil }
    yield
  ensure
    mapper.define_singleton_method(:after_commit, original)
  end

  setup do
    ensure_builtin_groups
    @admin = sign_in(create_test_user('planner_admin', true))
    grant_erp_permission(@admin, 'A_EMP')
    ensure_issue_fixtures
  end

  def make_issue(subject, start_date, due_date)
    issue = Issue.new(:project => @project, :tracker => @tracker, :author => @admin, :subject => subject,
                      :status => @issue_status, :priority => @priority, :assigned_to_id => @admin.id,
                      :start_date => start_date, :due_date => due_date)
    save_ignoring_fts(issue)
    issue
  end

  test 'an issue with no start date but a due date in the month is listed' do
    make_issue('PLAN-null-start', nil, Date.new(2026, 12, 15))
    with_plugin_settings('wktime_enable_time_module' => '1') do
      get '/wktime/planner', :params => { :month => 12, :year => 2026 }
      assert_response :success
      assert_includes response.body, 'PLAN-null-start'
    end
  end

  test 'an issue with a start date in the month and no due date is listed' do
    make_issue('PLAN-open-ended', Date.new(2026, 12, 3), nil)
    with_plugin_settings('wktime_enable_time_module' => '1') do
      get '/wktime/planner', :params => { :month => 12, :year => 2026 }
      assert_includes response.body, 'PLAN-open-ended'
    end
  end

  test 'an issue with neither date has no window and is not listed' do
    make_issue('PLAN-no-dates', nil, nil)
    with_plugin_settings('wktime_enable_time_module' => '1') do
      get '/wktime/planner', :params => { :month => 12, :year => 2026 }
      assert_not_includes response.body, 'PLAN-no-dates'
    end
  end

  test 'an issue outside the month is not listed' do
    make_issue('PLAN-january', Date.new(2027, 1, 5), Date.new(2027, 1, 20))
    with_plugin_settings('wktime_enable_time_module' => '1') do
      get '/wktime/planner', :params => { :month => 12, :year => 2026 }
      assert_not_includes response.body, 'PLAN-january'
    end
  end

  test 'the planner has the Issue and Resource sub sections' do
    with_plugin_settings('wktime_enable_time_module' => '1') do
      get '/wktime/planner'
      assert_response :success
      assert_includes response.body, 'aria-label="Planner"'
      assert_includes response.body, 'Issue Planner'
      assert_includes response.body, 'Resource Planner'
      assert_includes response.body, 'href="/wkplanner"'
    end
  end

  test 'the resource planner carries the same two sub sections' do
    get '/wkplanner', :params => { :date => '2026-12-16' }
    assert_response :success
    assert_includes response.body, 'aria-label="Planner"'
    assert_includes response.body, 'href="/wktime/planner"'
  end

  test 'a start date after the due date is refused with a message' do
    issue = make_issue('PLAN-order', Date.new(2026, 12, 10), Date.new(2026, 12, 12))
    with_plugin_settings('wktime_enable_time_module' => '1') do
      post '/wktime/update_planner_booking', :params => { :issue_id => issue.id, :start_date => '2026-12-20', :due_date => '2026-12-12' }
      assert_response :unprocessable_entity
      assert_includes response.body, 'Start date must be on or before the due date.'
      assert_equal Date.new(2026, 12, 10), issue.reload.start_date
    end
  end

  test 'a valid date change is saved' do
    issue = make_issue('PLAN-move', Date.new(2026, 12, 10), Date.new(2026, 12, 12))
    with_plugin_settings('wktime_enable_time_module' => '1') do
      without_full_text_search do
        post '/wktime/update_planner_booking', :params => { :issue_id => issue.id, :start_date => '2026-12-11', :due_date => '2026-12-18' }
      end
      assert_response :success
      issue.reload
      assert_equal Date.new(2026, 12, 11), issue.start_date
      assert_equal Date.new(2026, 12, 18), issue.due_date
    end
  end
end
