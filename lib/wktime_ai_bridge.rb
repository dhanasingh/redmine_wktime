# frozen_string_literal: true

# Universal AI bridge for redmine_wktime.
# Supports an explicit provider choice (Settings -> AI Integration) and falls
# back to auto-detection. Never has a hard dependency on any AI plugin.
module WktimeAiBridge
  PROVIDERS = {
    'redmine_sensei'       => 'Redmine Sensei',
    'redmine_ai_assistant' => 'Redmine AI Assistant',
    'redmine_ai_helper'    => 'Redmine AI Helper'
  }.freeze

  module_function

  def setting(key)
    (Setting.plugin_redmine_wktime || {})[key]
  rescue StandardError
    nil
  end

  # One row per known provider describing whether it is installed, enabled in
  # its own settings, and has working credentials.
  def statuses
    [sensei_status, assistant_status, helper_status]
  end

  def sensei_status
    installed = defined?(RedmineSensei::LlmClient)
    enabled = begin
      installed && RedmineSensei.enabled?
    rescue StandardError
      false
    end
    client = begin
      RedmineSensei::LlmClient.new if installed
    rescue StandardError
      nil
    end
    configured = begin
      client ? client.configured? : false
    rescue StandardError
      false
    end
    model = begin
      client&.model
    rescue StandardError
      nil
    end
    { :key => 'redmine_sensei', :name => PROVIDERS['redmine_sensei'],
      :installed => !!installed, :enabled => !!enabled, :configured => !!configured,
      :model => model, :usable => !!(installed && enabled && configured) }
  end

  def assistant_status
    installed = defined?(AiAssistant)
    chat = installed && AiAssistant.respond_to?(:chat)
    { :key => 'redmine_ai_assistant', :name => PROVIDERS['redmine_ai_assistant'],
      :installed => !!installed, :enabled => !!chat, :configured => !!chat,
      :model => nil, :usable => !!(installed && chat) }
  end

  def helper_status
    installed = defined?(RedmineAiHelper)
    { :key => 'redmine_ai_helper', :name => PROVIDERS['redmine_ai_helper'],
      :installed => !!installed, :enabled => !!installed, :configured => !!installed,
      :model => nil, :usable => !!installed }
  end

  def selected_setting
    setting('wktime_ai_provider').to_s
  end

  # :disabled means "never call AI", :auto means "first usable provider".
  def provider
    selected = selected_setting
    return nil if selected == 'disabled'

    if selected.present? && selected != 'auto'
      row = statuses.find { |s| s[:key] == selected }
      return (row && row[:usable]) ? selected.to_sym : nil
    end

    row = statuses.find { |s| s[:usable] }
    row ? row[:key].to_sym : nil
  end

  def available?
    !provider.nil?
  end

  def provider_name(key = provider)
    return nil unless key

    PROVIDERS[key.to_s] || key.to_s
  end

  def provider_model(key = provider)
    row = statuses.find { |s| s[:key] == key.to_s }
    row ? row[:model] : nil
  end

  # Performs the real call. Raises on failure so callers can report the reason.
  def ask_raw(prompt, system: 'You are an ERPmine/Redmine assistant.')
    key = provider
    raise 'No usable AI provider is configured' unless key

    case key
    when :redmine_sensei
      client = RedmineSensei::LlmClient.new
      raise 'Redmine Sensei is not configured' unless client.configured?

      res = client.chat([
        { :role => 'system', :content => system },
        { :role => 'user', :content => prompt }
      ])
      raise 'Redmine Sensei returned an empty response' if res.nil? || res.content.blank?

      res.content
    when :redmine_ai_assistant
      out = AiAssistant.chat(prompt, :system => system)
      raise 'Redmine AI Assistant returned an empty response' if out.blank?

      out
    when :redmine_ai_helper
      raise 'Redmine AI Helper has no supported chat entry point'
    else
      raise "Unknown AI provider: #{key}"
    end
  end

  # Never raises: used by the daily log so an AI outage cannot lose a log.
  def ask(prompt, system: 'You are an ERPmine/Redmine assistant.')
    ask_raw(prompt, :system => system)
  rescue StandardError => e
    Rails.logger.warn("[WktimeAiBridge] #{e.class}: #{e.message}") if defined?(Rails.logger)
    nil
  end

  # Connectivity test for Settings -> AI Integration.
  def verify(prompt: 'Reply with exactly: OK', timeout: 20)
    key = provider
    unless key
      return { :ok => false, :provider => selected_setting.presence || 'auto',
               :error => 'No usable AI provider. Check that the plugin is installed, enabled and configured.' }
    end

    started = Process.clock_gettime(Process::CLOCK_MONOTONIC)
    reply = nil
    error = nil
    thread = Thread.new do
      begin
        reply = ask_raw(prompt, :system => 'You are a connectivity test. Reply briefly.')
      rescue StandardError => e
        error = "#{e.class}: #{e.message}"
      end
    end
    unless thread.join(timeout)
      thread.kill
      return { :ok => false, :provider => key.to_s, :model => provider_model(key),
               :error => "Timed out after #{timeout}s" }
    end

    latency = ((Process.clock_gettime(Process::CLOCK_MONOTONIC) - started) * 1000).round
    if error
      { :ok => false, :provider => key.to_s, :model => provider_model(key), :latency_ms => latency, :error => error }
    else
      { :ok => true, :provider => key.to_s, :model => provider_model(key), :latency_ms => latency,
        :reply => reply.to_s.strip.truncate(200) }
    end
  end

  # Read-only diagnostics for MCP (inbound tool exposure). Not an AI provider.
  def mcp_status
    installed = defined?(RedmineMcp)
    tools = begin
      if defined?(ErpmineMcpHook) && ErpmineMcpHook.const_defined?(:ENDPOINTS)
        ErpmineMcpHook::ENDPOINTS.size
      else
        0
      end
    rescue StandardError
      0
    end
    { :key => 'redmine_mcp', :installed => !!installed, :tools => tools }
  end
end

if defined?(RedmineSensei) && RedmineSensei.respond_to?(:register_context_provider)
  RedmineSensei.register_context_provider(:wktime) do |issue, _rule|
    entries = TimeEntry.where(:issue_id => issue.id).sum(:hours)
    entries.positive? ? "Logged ERPmine/TimeEntry hours on issue: #{entries.round(2)}h" : ''
  end
end

module WktimeDailyLogGatePatch
  def self.included(base)
    base.before_action :enforce_wktime_daily_log_gate
  end

  private

  def enforce_wktime_daily_log_gate
    return unless User.current.logged?
    return unless (Setting.plugin_redmine_wktime || {})['wktime_daily_login_gate'].to_s == '1'

    # Only intercept full-page HTML GET navigation. POSTs must never be
    # redirected (that would silently discard submitted form data), and
    # XHR / JSON / CSV / PDF / attachment downloads must pass through untouched.
    return unless request.get?
    return unless request.format.html?
    return if request.xhr?
    return if controller_name == 'wkdailylog'
    return if controller_name == 'account'
    return if request.fullpath.to_s.start_with?('/wkdailylog')

    pending_date = wktime_pending_daily_log_date
    return unless pending_date

    target = wkdailylog_pending_path(:date => pending_date)
    redirect_to(target) unless request.fullpath.to_s == target
  end

  # Memoised per request: the gate runs as a before_action on every controller,
  # so the same lookup must not re-query each time.
  def wktime_pending_daily_log_date
    return @_wktime_pending_daily_log_date if defined?(@_wktime_pending_daily_log_date)

    @_wktime_pending_daily_log_date = WkDailyLog.pending_date(User.current)
  end
end
