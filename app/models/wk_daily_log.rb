# frozen_string_literal: true

class WkDailyLog < ActiveRecord::Base
  belongs_to :user
  has_many :answers, :class_name => 'WkDailyLogAnswer', :foreign_key => 'daily_log_id', :dependent => :destroy

  validates :user_id, :log_date, presence: true
  validates :log_date, uniqueness: { scope: :user_id }

  # Default questionnaire used when the admin has not configured one.
  DEFAULT_QUESTIONS = [
    'What did you complete today?',
    'What will you work on next?',
    'Any blockers or help needed?'
  ].freeze

  # Questions configured by the admin in
  # Settings -> Logout Configuration, one per line. Each line may end with
  # "|optional" to make it non-mandatory. Falls back to DEFAULT_QUESTIONS.
  def self.configured_questions
    raw = (Setting.plugin_redmine_wktime['wktime_logout_questions'] rescue nil).to_s
    lines = raw.split("\n").map(&:strip).reject(&:empty?)
    lines = DEFAULT_QUESTIONS if lines.empty?

    lines.map.with_index do |line, index|
      text, flag = line.split('|')
      { :position => index, :question => text.to_s.strip,
        :is_required => flag.to_s.strip.downcase != 'optional' }
    end.reject { |q| q[:question].empty? }
  end

  def answered_questions
    answers.reject { |a| a.answer.blank? }
  end

  # Returns the previous working day when the user has not filed a completed
  # work log for it (missing row or explicitly skipped), otherwise nil.
  #
  # This is what the "Require Previous Day's Work Log Before Login" gate uses,
  # so it must not depend on someone having clicked "Skip": an absent row for
  # the previous working day counts as outstanding. Weekends and configured
  # public holidays are skipped, and days before the account was created are
  # ignored.
  def self.pending_date(user, today = nil)
    return nil unless user&.logged?

    today = today || (user.respond_to?(:today) ? user.today : Date.current)
    date = previous_working_day(today.to_date)
    return nil unless date

    account_created = user.created_on&.to_date
    return nil if account_created && date < account_created

    log = where(user_id: user.id, log_date: date).first
    return nil if log && !log.skipped?

    date
  end

  # Backwards-compatible alias.
  def self.pending_previous_date(user, today = nil)
    pending_date(user, today)
  end

  def self.previous_working_day(date)
    candidate = date - 1
    limit = date - 31
    candidate -= 1 until working_day?(candidate) || candidate < limit
    working_day?(candidate) ? candidate : nil
  end

  def self.working_day?(date)
    return false if date.saturday? || date.sunday?

    !public_holiday_dates.include?(date.strftime('%Y-%m-%d'))
  end

  def self.public_holiday_dates
    list = (Setting.plugin_redmine_wktime['wktime_public_holiday'] rescue nil)
    return [] unless list.is_a?(Array)

    list.map { |holiday| holiday.to_s.split('|').first.to_s.strip }.reject(&:empty?)
  end

  # A slow or hanging AI provider must never block the logout request, so the
  # summary call is bounded. On timeout we fall back to the raw record.
  AI_SUMMARY_TIMEOUT = 10

  def self.ask_with_timeout(prompt, timeout)
    result = nil
    worker = Thread.new do
      result = WktimeAiBridge.ask(
        prompt,
        :system => 'You are a concise work-log assistant. Summarize the provided activity accurately.'
      )
    end
    if worker.join(timeout)
      result
    else
      worker.kill
      Rails.logger.warn("[WkDailyLog] AI summary timed out after #{timeout}s") if defined?(Rails.logger)
      nil
    end
  end

  def self.compile_for(user, date, user_notes)
    entries = TimeEntry.where(user_id: user.id, spent_on: date).includes(:issue, :project)
    journals = Journal.where(
      user_id: user.id,
      created_on: date.beginning_of_day..date.end_of_day,
      journalized_type: 'Issue'
    ).where.not(notes: [nil, '']).includes(:journalized)

    lines = []
    lines << "User Notes: #{user_notes}" if user_notes.present?

    if entries.any?
      lines << ''
      lines << 'Time Entries:'
      entries.each do |te|
        issue_label = te.issue ? "##{te.issue_id} (#{te.issue.subject})" : te.project&.name
        lines << "- #{te.hours.round(2)}h on #{issue_label}: #{te.comments}"
      end
    end

    if journals.any?
      lines << ''
      lines << 'Issue Comments:'
      journals.each do |j|
        issue = j.journalized
        lines << "- ##{issue&.id} (#{issue&.subject}): #{j.notes.to_s.truncate(160)}"
      end
    end

    raw_summary = lines.join("\n").strip
    raw_summary = "No recorded Redmine activity for #{date}." if raw_summary.blank?

    if defined?(WktimeAiBridge) && WktimeAiBridge.available?
      ai_text = ask_with_timeout(
        "Summarize this user's daily work log concisely in bullet points:\n\n#{raw_summary}",
        AI_SUMMARY_TIMEOUT
      )
      if ai_text.present?
        return [ai_text, true, raw_summary,
                WktimeAiBridge.provider.to_s, WktimeAiBridge.provider_model]
      end
    end

    [raw_summary, false, raw_summary, nil, nil]
  end
end
