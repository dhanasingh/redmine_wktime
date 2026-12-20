require_relative '../wktime_test_helper'

class WkPlannerPagesTest < WktimePagesTestCase
  # Runs the block with extra plugin settings and puts the previous hash back.
  def with_plugin_settings(values)
    previous = Setting.plugin_redmine_wktime
    Setting.plugin_redmine_wktime = (previous || {}).merge(values)
    yield
  ensure
    Setting.plugin_redmine_wktime = previous || {}
  end

  setup do
    @admin = sign_in(create_test_user('wkt_planner_admin', true))
    grant_erp_permission(@admin, 'A_EMP')
    WkPlannerDashboardWidget.where(:user_id => @admin.id).delete_all
    WkPlannerCapacity.reset_cache!
  end

  def book(user, title, date, from_hour, to_hour)
    WkResourceBooking.create!(:item_type => 'meeting', :title => title, :user_id => user.id,
                              :start_at => Time.zone.local(date.year, date.month, date.day, from_hour, 0),
                              :end_at => Time.zone.local(date.year, date.month, date.day, to_hour, 0),
                              :created_by_user_id => @admin.id)
  end

  test 'capacity page shows the KPI cards and a shortage day for an overbooked day' do
    WkResourceBooking.create!(:item_type => 'meeting', :title => 'Long meeting', :user_id => @admin.id,
                              :start_at => Time.zone.local(2026, 12, 18, 8, 0),
                              :end_at => Time.zone.local(2026, 12, 18, 17, 0),
                              :created_by_user_id => @admin.id)
    get '/wkplanner/capacity', :params => { :from => '2026-12-01', :to => '2026-12-31' }
    assert_response :success
    body = response.body
    assert_includes body, 'Capacity Planning'
    assert_includes body, 'wk-planner-kpi-value">9.0 h'
    assert_includes body, 'wk-band-overbooked'
    assert_includes table_row_for(body, @admin.name), '>1<'
  end

  test 'capacity page renders each employee and the utilization band' do
    get '/wkplanner/capacity', :params => { :from => '2026-12-01', :to => '2026-12-31' }
    assert_response :success
    row = table_row_for(response.body, @admin.name)
    assert_includes row, 'wk-band-free'
    assert_includes row, '0.0%'
  end

  test 'the user filter limits the capacity table to that employee' do
    other = create_test_user('wkt_planner_other')
    get '/wkplanner/capacity', :params => { :from => '2026-12-01', :to => '2026-12-31', :user_id => other.id }
    assert_response :success
    table = response.body[/<table class="(?:wk-list-table|rhr-table)">.*?<\/table>/m].to_s
    assert_includes table, other.name
    assert_not_includes table, @admin.name
  end

  test 'forecast page renders the four windows, three months and the shortage column' do
    get '/wkplanner/forecast', :params => { :date => '2026-12-18' }
    assert_response :success
    body = response.body
    assert_includes body, 'Next 30 days'
    assert_includes body, 'Next 60 days'
    assert_includes body, 'Next 90 days'
    assert_includes body, 'Next 180 days'
    assert_includes body, 'Dec 2026'
    assert_includes body, 'Jan 2027'
    assert_includes body, 'Feb 2027'
    assert_includes body, 'Shortage days (90 days)'
  end

  test 'forecast flags a month whose bookings exceed the capacity' do
    WkResourceBooking.create!(:item_type => 'meeting', :title => 'All hands', :user_id => @admin.id,
                              :start_at => Time.zone.local(2026, 12, 1, 8, 0),
                              :end_at => Time.zone.local(2026, 12, 31, 23, 59),
                              :created_by_user_id => @admin.id)
    get '/wkplanner/forecast', :params => { :date => '2026-12-18' }
    assert_response :success
    assert_includes response.body, 'Overallocated'
    row = table_row_for(response.body, @admin.name)
    assert_includes row, 'wk-band-overbooked'
  end

  test 'a user without an HR permission cannot open the capacity page' do
    sign_in(create_test_user('wkt_planner_plain'))
    get '/wkplanner/capacity'
    assert_response :forbidden
  end

  test 'the planner pages sit on the HR tab bar and not on the ERP product tabs' do
    get '/wkplanner/capacity', :params => { :date => '2026-12-18' }
    assert_response :success
    assert_includes response.body, 'tab-wkplanner'
    assert_not_includes response.body, 'tab-wkproduct'
  end

  test 'the capacity page has a cross link to every planner screen' do
    get '/wkplanner/capacity', :params => { :date => '2026-12-18' }
    assert_response :success
    %w[/wkplanner/capacity /wkplanner/forecast /wkplanner/balancing /wkplanner/dashboard].each do |path|
      assert_includes response.body, "href=\"#{path}"
    end
  end

  # ---------- CSV export ----------

  test 'every planner screen offers a csv download' do
    book(@admin, 'Csv booking', Date.new(2026, 12, 16), 9, 12)
    [{ :path => '/wkplanner.csv', :params => { :date => '2026-12-16', :view => 'week' }, :header => 'Employee' },
     { :path => '/wkplanner/capacity.csv', :params => { :start => '2026-12-01', :end => '2026-12-31' }, :header => 'Employee' },
     { :path => '/wkplanner/forecast.csv', :params => { :date => '2026-12-18' }, :header => 'Employee' },
     { :path => '/wkplanner/balancing.csv', :params => { :start => '2026-12-16', :end => '2026-12-16' }, :header => 'Kind' },
     { :path => '/wkplanner/dashboard.csv', :params => { :start => '2026-12-01', :end => '2026-12-31' }, :header => 'Employee' }].each do |request|
      get request[:path], :params => request[:params]
      assert_response :success, request[:path]
      assert response.media_type.to_s.start_with?('text/csv'), request[:path]
      lines = response.body.lines.map(&:chomp)
      assert_includes lines.first, request[:header], request[:path]
      assert lines.size >= 1, "#{request[:path]} must return at least the header"
    end
  end

  test 'the capacity csv carries the numbers of the table' do
    book(@admin, 'Csv booking', Date.new(2026, 12, 16), 9, 12)
    get '/wkplanner/capacity.csv', :params => { :start => '2026-12-16', :end => '2026-12-16', :user_id => @admin.id }
    assert_response :success
    row = response.body.lines.map(&:chomp).detect { |line| line.start_with?(/"?#{Regexp.escape(@admin.name)}/) }
    assert_not_nil row, response.body
    assert_includes row, '3.0'
    assert_includes row, '8.0'
  end

  test 'the balancing csv lists the suggestion with its kind and hours' do
    book(@admin, 'Morning block', Date.new(2026, 12, 18), 9, 14)
    book(@admin, 'Afternoon block', Date.new(2026, 12, 18), 14, 18)
    get '/wkplanner/balancing.csv', :params => { :start => '2026-12-18', :end => '2026-12-18' }
    assert_response :success
    lines = response.body.lines.map(&:chomp)
    assert_includes lines.first, 'Kind'
    row = lines.detect { |line| line.include?('Morning block') }
    assert_not_nil row
    cells = row.split(',')
    # with a free colleague the suggestion is a reassign, otherwise a delay to
    # the next free day - the target column says which
    assert_includes %w[reassign delay], cells[0]
    assert_equal @admin.name, cells[1]
    if cells[0] == 'reassign'
      assert cells[2].present?
    else
      assert_match(/\A\d{4}-\d{2}-\d{2}\z/, cells[2])
    end
    assert_includes row, '5.0'
    assert_includes row, '2026-12-18'
  end

  test 'the html screens link to their csv export' do
    get '/wkplanner/capacity', :params => { :start => '2026-12-01', :end => '2026-12-31' }
    assert_response :success
    assert_match(/\/wkplanner\/capacity\.csv|format=csv/, response.body)
  end

  test 'the legacy icon compatibility stylesheet is loaded on every page' do
    get '/my/page'
    assert_response :success
    assert_includes response.body, 'legacy-icons-compat'
  end

  # ---------- naming: issue planner vs resource planner ----------

  test 'the old screen is called Issue Planner and links to the resource planner' do
    ensure_issue_fixtures
    with_plugin_settings('wktime_enable_time_module' => '1') do
      get '/wktime/planner'
      assert_response :success
      assert_includes response.body, 'Issue Planner'
      assert_includes response.body, 'Start and due dates of the issues assigned to you'
      assert_includes response.body, '/wkplanner'
    end
  end

  test 'the resource planner grid links back to the issue planner' do
    get '/wkplanner', :params => { :date => '2026-12-16' }
    assert_response :success
    assert_includes response.body, '/wktime/planner'
  end

  test 'the old hardcoded toolbar button is gone' do
    get '/wkplanner', :params => { :date => '2026-12-16' }
    assert_response :success
    assert_not_includes response.body, 'rpBtn'
  end

  # ---------- issue planner menu entry ----------

  test 'the issue planner sits in the top menu with the sprite icon only' do
    ensure_issue_fixtures
    with_plugin_settings('wktime_enable_time_module' => '1', 'wktime_planner_menu' => 'top') do
      get '/my/page'
      assert_response :success
      link = response.body[/<a[^>]*href="\/wktime\/planner"[^>]*>.*?<\/a>/m].to_s
      assert_not_nil link, 'top menu must link to the issue planner'
      assert_includes link, 'Issue Planner'
      # the sprite icon alone: the legacy `icon icon-time` class put the raster
      # icon next to the sprite one and pushed the item out of line
      assert_includes link, 'icon--time'
      assert_includes link, '<svg'
      assert_not_includes link, 'icon icon-time'
    end
  end

  test 'the issue planner moves to the administration menu when the setting is admin' do
    ensure_issue_fixtures
    with_plugin_settings('wktime_enable_time_module' => '1', 'wktime_planner_menu' => 'admin') do
      get '/admin'
      assert_response :success
      assert_includes response.body, 'href="/wktime/planner"'
      get '/my/page'
      assert_response :success
      assert_not_includes response.body, 'href="/wktime/planner"'
    end
  end

  test 'the issue planner entry is hidden when the setting is hide' do
    ensure_issue_fixtures
    with_plugin_settings('wktime_enable_time_module' => '1', 'wktime_planner_menu' => 'hide') do
      get '/my/page'
      assert_response :success
      assert_not_includes response.body, 'href="/wktime/planner"'
      get '/admin'
      assert_response :success
      assert_not_includes response.body, 'href="/wktime/planner"'
    end
  end

  test 'the issue planner menu location is selectable in the plugin settings' do
    session[:sudo_timestamp] = Time.current.to_i
    get '/settings/plugin/redmine_wktime', :params => { :tab => 'ui_preferences' }
    assert_response :success
    assert_includes response.body, 'settings[wktime_planner_menu]'
    assert_includes response.body, 'Issue planner menu location'
    assert_includes response.body, 'ERPmine menu location'
    field = response.body[/<select[^>]*name="settings\[wktime_planner_menu\]".*?<\/select>/m].to_s
    assert_includes field, 'value="top"'
    assert_includes field, 'value="admin"'
    assert_includes field, 'value="hide"'
  end

  test 'the issue planner entry needs the time module enabled' do
    ensure_issue_fixtures
    with_plugin_settings('wktime_enable_time_module' => '0', 'wktime_planner_menu' => 'top') do
      get '/my/page'
      assert_response :success
      assert_not_includes response.body, 'href="/wktime/planner"'
    end
  end

  # ---------- grid and bookings ----------

  test 'the grid renders the week with the booking form' do
    get '/wkplanner', :params => { :date => '2026-12-16', :view => 'week' }
    assert_response :success
    body = response.body
    assert_includes body, 'new-booking'
    assert_includes body, 'booking[item_type]'
    assert_includes body, '2026-12-14'
    assert_includes body, '2026-12-20'
  end

  test 'a booking posted from the grid is created and shown' do
    post '/wkplanner/bookings', :params => { :booking => { :item_type => 'meeting', :title => 'Grid booking',
                                                           :user_id => @admin.id,
                                                           :start_at => '2026-12-16T09:00',
                                                           :end_at => '2026-12-16T11:00' },
                                            :view => 'week' }
    assert_response :redirect
    booking = WkResourceBooking.find_by(:title => 'Grid booking')
    assert_not_nil booking
    assert_equal @admin.id, booking.user_id
    get '/wkplanner', :params => { :date => '2026-12-16', :view => 'week' }
    assert_includes response.body, 'Grid booking'
  end

  test 'a conflicting booking is shown back with the override button, then saved on override' do
    book(@admin, 'Existing block', Date.new(2026, 12, 16), 9, 12)
    params = { :booking => { :item_type => 'meeting', :title => 'Clashing booking', :user_id => @admin.id,
                             :start_at => '2026-12-16T11:00', :end_at => '2026-12-16T13:00' }, :view => 'week' }
    assert_no_difference 'WkResourceBooking.count' do
      post '/wkplanner/bookings', :params => params
    end
    assert_response :success
    assert_includes response.body, 'Clashing booking'
    assert_includes response.body, 'override_conflict'

    assert_difference 'WkResourceBooking.count', 1 do
      post '/wkplanner/bookings', :params => params.merge(:override_conflict => '1')
    end
    assert_response :redirect
  end

  test 'a booking can be deleted from the grid' do
    booking = book(@admin, 'Temporary booking', Date.new(2026, 12, 16), 9, 10)
    assert_difference 'WkResourceBooking.count', -1 do
      delete "/wkplanner/bookings/#{booking.id}"
    end
    assert_response :redirect
  end

  test 'a day without capacity lists every booking on it' do
    saturday = Date.new(2026, 12, 19)
    book(@admin, 'Weekend one', saturday, 9, 10)
    book(@admin, 'Weekend two', saturday, 11, 12)
    get '/wkplanner', :params => { :date => '2026-12-16', :view => 'week' }
    assert_response :success
    assert_includes response.body, 'Weekend one'
    assert_includes response.body, 'Weekend two'
  end

  test 'saving a booking keeps the grid filters' do
    post '/wkplanner/bookings', :params => { :booking => { :item_type => 'meeting', :title => 'Filtered booking',
                                                           :user_id => @admin.id,
                                                           :start_at => '2026-12-16T09:00',
                                                           :end_at => '2026-12-16T10:00' },
                                            :view => 'week', :project_id => '12', :item_type => 'meeting', :q => 'x' }
    assert_response :redirect
    location = response.location.to_s
    assert_includes location, 'project_id=12'
    assert_includes location, 'item_type=meeting'
    assert_includes location, 'q=x'
    assert_includes location, 'view=week'
  end

  test 'a booking payload that is not a hash is rejected instead of raising' do
    assert_no_difference 'WkResourceBooking.count' do
      post '/wkplanner/bookings', :params => { :booking => 'nonsense' }
    end
    assert_response :success
    assert_includes response.body, 'new-booking'
  end

  test 'the capacity screen accepts start and end and its tabs carry the range' do
    get '/wkplanner/capacity', :params => { :start => '2026-12-01', :end => '2026-12-15' }
    assert_response :success
    assert_includes response.body, '2026-12-01'
    assert_includes response.body, '2026-12-15'
    assert_includes response.body, 'start=2026-12-01'
    assert_includes response.body, 'end=2026-12-15'
    assert_includes response.body, 'end=2026-12-15&amp;'
  end

  test 'another employee cannot delete a booking they do not own' do
    booking = book(@admin, 'Admin booking', Date.new(2026, 12, 16), 9, 10)
    sign_in(create_test_user('wkt_planner_other2'))
    assert_no_difference 'WkResourceBooking.count' do
      delete "/wkplanner/bookings/#{booking.id}"
    end
    assert_response :forbidden
  end

  # ---------- balancing ----------

  test 'balancing lists a suggestion for an overbooked day' do
    book(@admin, 'Morning block', Date.new(2026, 12, 18), 9, 14)
    book(@admin, 'Afternoon block', Date.new(2026, 12, 18), 14, 18)
    get '/wkplanner/balancing', :params => { :start => '2026-12-18', :end => '2026-12-18' }
    assert_response :success
    assert_includes response.body, 'Balancing'
    assert_includes response.body, 'Morning block'
    assert_includes response.body, 'balancing/apply'
  end

  test 'balancing shows the empty state when nobody is overbooked' do
    get '/wkplanner/balancing', :params => { :start => '2026-12-18', :end => '2026-12-18' }
    assert_response :success
    assert_includes response.body, 'No overbooked employee in this range.'
  end

  test 'applying a reassign suggestion moves the booking to the colleague' do
    colleague = create_test_user('wkt_planner_colleague')
    first = book(@admin, 'Morning block', Date.new(2026, 12, 18), 9, 14)
    book(@admin, 'Afternoon block', Date.new(2026, 12, 18), 14, 18)
    post '/wkplanner/balancing/apply', :params => { :booking_id => first.id, :kind => 'reassign',
                                                    :to_user_id => colleague.id, :start => '2026-12-18',
                                                    :end => '2026-12-18' }
    assert_response :redirect
    assert_equal colleague.id, first.reload.user_id
  end

  test 'applying a delay suggestion moves the booking to the new date' do
    booking = book(@admin, 'Long meeting', Date.new(2026, 12, 18), 9, 18)
    post '/wkplanner/balancing/apply', :params => { :booking_id => booking.id, :kind => 'delay',
                                                    :to_date => '2026-12-21', :start => '2026-12-18',
                                                    :end => '2026-12-18' }
    assert_response :redirect
    booking.reload
    assert_equal Date.new(2026, 12, 21), booking.start_at.to_date
    assert_equal 9, booking.start_at.hour
    assert_equal 18, booking.end_at.hour
  end

  test 'a delay suggestion is refused when the target day filled up in the meantime' do
    booking = book(@admin, 'Long meeting', Date.new(2026, 12, 18), 9, 18)
    # the page said "move it to monday", but monday is booked out now
    book(@admin, 'Monday morning', Date.new(2026, 12, 21), 8, 12)
    book(@admin, 'Monday afternoon', Date.new(2026, 12, 21), 12, 13)
    post '/wkplanner/balancing/apply', :params => { :booking_id => booking.id, :kind => 'delay',
                                                    :to_date => '2026-12-21', :date => '2026-12-18',
                                                    :hours => '9', :start => '2026-12-18', :end => '2026-12-18' }
    assert_response :redirect
    assert_equal Date.new(2026, 12, 18), booking.reload.start_at.to_date
    assert_includes flash[:error].to_s, 'no room left'
  end

  test 'a reassign suggestion is refused when the colleague filled up in the meantime' do
    colleague = create_test_user('wkt_planner_full_colleague')
    booking = book(@admin, 'Morning block', Date.new(2026, 12, 18), 9, 14)
    book(colleague, 'Fills the day', Date.new(2026, 12, 18), 8, 18)
    post '/wkplanner/balancing/apply', :params => { :booking_id => booking.id, :kind => 'reassign',
                                                    :to_user_id => colleague.id, :date => '2026-12-18',
                                                    :hours => '5', :start => '2026-12-18', :end => '2026-12-18' }
    assert_response :redirect
    assert_equal @admin.id, booking.reload.user_id
    assert_includes flash[:error].to_s, 'no room left'
  end

  test 'a delay suggestion is still applied while the target day has room' do
    booking = book(@admin, 'Four hour meeting', Date.new(2026, 12, 18), 9, 13)
    post '/wkplanner/balancing/apply', :params => { :booking_id => booking.id, :kind => 'delay',
                                                    :to_date => '2026-12-21', :date => '2026-12-18',
                                                    :hours => '4', :start => '2026-12-18', :end => '2026-12-18' }
    assert_response :redirect
    assert_equal Date.new(2026, 12, 21), booking.reload.start_at.to_date
    assert_equal 9, booking.start_at.hour
  end

  test 'the dedicated planner permission opens the planner without an HR admin privilege' do
    planner_only = sign_in(create_test_user('wkt_planner_only'))
    get '/wkplanner/capacity'
    assert_response :forbidden
    grant_erp_permission(planner_only, 'A_PLANNER')
    get '/wkplanner/capacity', :params => { :date => '2026-12-16' }
    assert_response :success
    get '/wkplanner', :params => { :date => '2026-12-16' }
    assert_response :success
    assert_includes response.body, 'new-booking'
  end

  test 'a user without permission cannot apply a balancing suggestion' do
    booking = book(@admin, 'Long meeting', Date.new(2026, 12, 18), 9, 18)
    other = sign_in(create_test_user('wkt_planner_plain2'))
    post '/wkplanner/balancing/apply', :params => { :booking_id => booking.id, :kind => 'delay',
                                                    :to_date => '2026-12-21' }
    assert_response :forbidden
    assert_equal Date.new(2026, 12, 18), booking.reload.start_at.to_date
    assert_not_equal other.id, booking.user_id
  end

  # ---------- dashboard ----------

  test 'the dashboard renders the eight default widgets' do
    get '/wkplanner/dashboard', :params => { :start => '2026-12-01', :end => '2026-12-31' }
    assert_response :success
    body = response.body
    %w[Team\ Capacity Overbooked\ Resources Resource\ Utilization Upcoming\ Leave Workload\ Trend
       Resource\ Forecast Project\ Allocation Utilization\ Heatmap].each do |title|
      assert_includes body, title
    end
    assert_includes body, 'Available'
    assert_includes body, 'Next 30 days'
  end

  test 'a widget can be added, moved and removed for the current user' do
    post '/wkplanner/dashboard/widgets', :params => { :widget_key => 'booking_summary',
                                                      :start => '2026-12-01', :end => '2026-12-31' }
    assert_response :redirect
    keys = WkPlannerDashboardWidget.for_user(@admin.id)
    assert_includes keys, 'booking_summary'
    assert_equal WkPlannerDashboardWidget::DEFAULT_KEYS.size + 1, keys.size

    get '/wkplanner/dashboard', :params => { :start => '2026-12-01', :end => '2026-12-31' }
    assert_includes response.body, 'Booking Summary'

    post "/wkplanner/dashboard/widgets/booking_summary/move", :params => { :direction => 'up' }
    assert_response :redirect
    keys = WkPlannerDashboardWidget.for_user(@admin.id)
    assert_equal keys.size - 2, keys.index('booking_summary')

    delete '/wkplanner/dashboard/widgets/booking_summary'
    assert_response :redirect
    refute_includes WkPlannerDashboardWidget.for_user(@admin.id), 'booking_summary'
  end

  test 'the last remaining widget cannot be removed' do
    WkPlannerDashboardWidget.replace_for(@admin.id, %w[team_capacity])
    delete '/wkplanner/dashboard/widgets/team_capacity'
    assert_response :redirect
    assert_equal %w[team_capacity], WkPlannerDashboardWidget.for_user(@admin.id)
  end

  test 'an unknown widget is rejected' do
    post '/wkplanner/dashboard/widgets', :params => { :widget_key => 'nonsense' }
    assert_response :redirect
    assert_equal WkPlannerDashboardWidget::DEFAULT_KEYS, WkPlannerDashboardWidget.for_user(@admin.id)
  end

  test 'the dashboard shows live numbers for the range' do
    book(@admin, 'Build the thing', Date.new(2026, 12, 18), 9, 17)
    get '/wkplanner/dashboard', :params => { :start => '2026-12-01', :end => '2026-12-31' }
    assert_response :success
    assert_includes response.body, '8.0 h'
  end

  private

  def table_row_for(body, name)
    table = body[/<table class="wk-list-table">.*?<\/table>/m].to_s
    table.scan(/<tr[^>]*>.*?<\/tr>/m).find { |row| row.include?(name) } || ''
  end
end
