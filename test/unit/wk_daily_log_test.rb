require File.expand_path('../../test_helper', __FILE__)

class WkDailyLogTest < ActiveSupport::TestCase
  def setup
    @user = users(:users_001)
    WkDailyLog.where(user_id: @user.id).delete_all
  end

  def teardown
    WkDailyLog.where(user_id: @user.id).delete_all
  end

  def test_previous_working_day_skips_weekend_from_monday
    assert_equal Date.new(2026, 12, 4), WkDailyLog.previous_working_day(Date.new(2026, 12, 7))
  end

  def test_previous_working_day_from_saturday
    assert_equal Date.new(2026, 12, 4), WkDailyLog.previous_working_day(Date.new(2026, 12, 5))
  end

  def test_working_day_detection
    assert_not WkDailyLog.working_day?(Date.new(2026, 12, 6))
    assert WkDailyLog.working_day?(Date.new(2026, 12, 4))
  end

  def test_gated_when_no_log_row_exists
    assert_equal WkDailyLog.previous_working_day(Date.current), WkDailyLog.pending_date(@user)
  end

  def test_not_gated_when_previous_working_day_completed
    date = WkDailyLog.previous_working_day(Date.current)
    WkDailyLog.create!(user_id: @user.id, log_date: date, skipped: false)
    assert_nil WkDailyLog.pending_date(@user)
  end

  def test_gated_when_previous_working_day_skipped
    date = WkDailyLog.previous_working_day(Date.current)
    WkDailyLog.create!(user_id: @user.id, log_date: date, skipped: true)
    assert_equal date, WkDailyLog.pending_date(@user)
  end

  def test_older_skip_does_not_hijack_the_gate
    previous = WkDailyLog.previous_working_day(Date.current)
    older = WkDailyLog.previous_working_day(previous)
    WkDailyLog.create!(user_id: @user.id, log_date: older, skipped: true)
    assert_equal previous, WkDailyLog.pending_date(@user)
  end

  def test_configured_questions_uses_setting
    stub_questions("What did you do?\nAny blockers?|optional")
    questions = WkDailyLog.configured_questions
    assert_equal 2, questions.size
    assert_equal 'What did you do?', questions[0][:question]
    assert questions[0][:is_required]
    assert_not questions[1][:is_required]
    assert_equal 1, questions[1][:position]
  end

  def test_configured_questions_falls_back_to_defaults
    stub_questions('')
    assert_equal WkDailyLog::DEFAULT_QUESTIONS.size, WkDailyLog.configured_questions.size
  end

  def test_required_answers_must_be_present
    log = WkDailyLog.create!(user_id: @user.id, log_date: Date.current - 10)
    answer = log.answers.build(position: 0, question: 'Q1', answer: '', is_required: true)
    assert_not answer.valid?
    answer.is_required = false
    assert answer.valid?
  end

  def test_answered_questions_excludes_blanks
    log = WkDailyLog.create!(user_id: @user.id, log_date: Date.current - 11)
    log.answers.create!(position: 0, question: 'Q1', answer: 'done', is_required: true)
    log.answers.create!(position: 1, question: 'Q2', answer: '', is_required: false)
    assert_equal ['Q1'], log.reload.answered_questions.map(&:question)
  end

  private

  def stub_questions(value)
    original = Setting.plugin_redmine_wktime.is_a?(Hash) ? Setting.plugin_redmine_wktime : {}
    Setting.define_singleton_method(:plugin_redmine_wktime) do
      original.merge('wktime_logout_questions' => value)
    end
  end

  def test_pending_date_accepts_explicit_today
    target = Date.new(2026, 12, 7) # Monday
    expected = Date.new(2026, 12, 4) # Friday
    assert_equal expected, WkDailyLog.pending_date(@user, target)
  end

  def test_pending_date_is_nil_once_previous_day_completed
    target = Date.new(2026, 12, 7)
    WkDailyLog.create!(user_id: @user.id, log_date: Date.new(2026, 12, 4), skipped: false)
    assert_nil WkDailyLog.pending_date(@user, target)
  end

  def test_gate_lookup_is_memoised_per_request
    method = WktimeDailyLogGatePatch.instance_method(:wktime_pending_daily_log_date)
    klass = Class.new { define_method(:wktime_pending_daily_log_date, method) }
    instance = klass.new
    instance.wktime_pending_daily_log_date
    assert instance.instance_variable_defined?(:@_wktime_pending_daily_log_date)
  end
end
