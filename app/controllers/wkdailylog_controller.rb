# frozen_string_literal: true

class WkdailylogController < WkbaseController
  menu_item :wkattendance
  include WktimeHelper

  before_action :require_login

  def status
    today_log = WkDailyLog.find_by(user_id: User.current.id, log_date: user_today)
    render json: {
      done: today_log.present? && !today_log.skipped?,
      skipped: today_log&.skipped? || false
    }
  end

  # Read-only preview of what Redmine already knows about the day, shown to the
  # user while they answer the questionnaire.
  def preview
    date = requested_date || user_today
    _summary, _ai, raw = WkDailyLog.compile_for(User.current, date, '')
    render json: { date: date.to_s, record: raw }
  end

  def pending
    requested = requested_date
    @log_date = requested || pending_log_date

    if @log_date.blank?
      redirect_to home_path, :notice => l(:notice_wk_no_pending_log)
      return
    end

    @log = WkDailyLog.find_or_initialize_by(user_id: User.current.id, log_date: @log_date)
    @questions = questionnaire_for(@log)
  end

  def create
    log_date = requested_date || user_today
    log = WkDailyLog.find_or_initialize_by(user_id: User.current.id, log_date: log_date)

    if params[:skip].to_s == '1'
      log.update!(:skipped => true, :user_notes => params[:user_notes].to_s)
      return respond_to do |format|
        format.json { render json: { :ok => true, :skipped => true } }
        format.html { redirect_to home_path }
      end
    end

    questions = questionnaire_for(log)
    answers = extract_answers(questions)
    missing = required_unanswered(questions, answers)

    if missing.any?
      return respond_to do |format|
        format.json { render json: { :ok => false, :error => "Please answer: #{missing.join(', ')}" }, :status => :unprocessable_entity }
        format.html do
          flash[:error] = "Please answer: #{missing.join(', ')}"
          redirect_to wkdailylog_pending_path(:date => log_date)
        end
      end
    end

    summary, ai_used, raw, ai_provider, ai_model =
      WkDailyLog.compile_for(User.current, log_date, params[:user_notes].to_s.strip)

    WkDailyLog.transaction do
      log.update!(
        :user_notes => params[:user_notes].to_s.strip,
        :compiled_summary => summary,
        :compiled_raw => raw,
        :ai_generated => ai_used,
        :ai_provider => ai_provider,
        :ai_model => ai_model,
        :skipped => false
      )
      log.answers.destroy_all
      questions.each_with_index do |question, index|
        answer_text = answers[index].to_s.strip
        next if answer_text.empty? && !question[:is_required]

        log.answers.create!(
          :position => question[:position],
          :question => question[:question],
          :answer => answer_text,
          :is_required => question[:is_required]
        )
      end
    end

    respond_to do |format|
      format.json { render json: { :ok => true, :ai_generated => ai_used, :summary => summary } }
      format.html { redirect_to home_path, :notice => l(:notice_wk_daily_log_saved) }
    end
  rescue StandardError => e
    Rails.logger.error("[WkDailyLog] save failed: #{e.class}: #{e.message}")
    respond_to do |format|
      format.json { render json: { :ok => false, :error => e.message }, :status => :unprocessable_entity }
      format.html do
        flash[:error] = e.message
        redirect_to wkdailylog_pending_path(:date => log_date)
      end
    end
  end

  private

  def user_today
    User.current.respond_to?(:today) ? User.current.today : Date.current
  end

  # Memoised for the request so the gate and the pending page share one query.
  def pending_log_date
    return @_wktime_pending_log_date if defined?(@_wktime_pending_log_date)

    @_wktime_pending_log_date = WkDailyLog.pending_date(User.current)
  end

  def requested_date
    return nil if params[:log_date].blank? && params[:date].blank?

    Date.parse((params[:log_date] || params[:date]).to_s)
  rescue ArgumentError
    nil
  end

  # Questions to ask: already-asked questions when the log has answers,
  # otherwise the currently configured questionnaire.
  def questionnaire_for(log)
    if log.persisted? && log.answers.any?
      log.answers.map do |answer|
        { :position => answer.position, :question => answer.question, :is_required => answer.is_required }
      end
    else
      WkDailyLog.configured_questions
    end
  end

  def extract_answers(questions)
    submitted = params[:answers]
    return [] if submitted.blank?

    values = submitted.is_a?(Array) ? submitted : submitted.to_unsafe_h.sort_by { |k, _| k.to_i }.map { |_, v| v }
    questions.each_index.map { |i| values[i].to_s }
  end

  def required_unanswered(questions, answers)
    questions.each_with_index.select do |question, index|
      question[:is_required] && answers[index].to_s.strip.empty?
    end.map { |question, _| question[:question] }
  end
end
