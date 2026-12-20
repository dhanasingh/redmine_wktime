# frozen_string_literal: true

require_relative 'wktime_ai_mcp_client'
require_relative 'wktime_ai_local_client'

# The plugin's single door to AI.
#
# Two ways in, neither of which names an AI plugin:
#   * :global - the shared AI of the installation, an MCP endpoint whose
#     `ai_chat` tool is called (WktimeAiMcpClient);
#   * :local  - ERPmine's own OpenAI-compatible endpoint, model and key
#     (WktimeAiLocalClient), for installations with no shared AI.
# Settings -> AI Integration picks between them (auto, global, local, disabled).
module WktimeAiBridge
  PROVIDER_GLOBAL = :global
  PROVIDER_LOCAL = :local

  module_function

  def setting(key)
    (Setting.plugin_redmine_wktime || {})[key]
  rescue StandardError
    nil
  end

  # One row per way in, in the order they are tried.
  def statuses
    [global_status, local_status]
  end

  def global_status
    address = WktimeAiMcpClient.url.present?
    secret = WktimeAiMcpClient.token.present? || WktimeAiMcpClient.oauth?
    { :key => PROVIDER_GLOBAL.to_s, :name => provider_name(PROVIDER_GLOBAL),
      :address_set => address, :token_set => secret,
      :configured => (address && secret), :model => nil,
      :usable => (address && secret) }
  end

  def local_status
    address = WktimeAiLocalClient.url.present?
    model = WktimeAiLocalClient.model.present?
    { :key => PROVIDER_LOCAL.to_s, :name => provider_name(PROVIDER_LOCAL),
      :address_set => address, :token_set => WktimeAiLocalClient.api_key.present?,
      :configured => (address && model), :model => (address && model ? WktimeAiLocalClient.model : nil),
      :usable => (address && model) }
  end

  def selected_setting
    value = setting('wktime_ai_provider').to_s
    value.presence || 'auto'
  end

  # disabled never calls AI; global and local name one way in; auto takes the
  # shared AI when it is configured and falls back to ERPmine's own endpoint.
  def provider
    case selected_setting
    when 'disabled' then nil
    when 'global' then global_status[:usable] ? PROVIDER_GLOBAL : nil
    when 'local' then local_status[:usable] ? PROVIDER_LOCAL : nil
    else
      return PROVIDER_GLOBAL if global_status[:usable]

      local_status[:usable] ? PROVIDER_LOCAL : nil
    end
  end

  def available?
    !provider.nil?
  end

  def provider_name(key = provider)
    case key.to_s
    when 'global' then I18n.t(:label_ai_global, :default => 'Global AI (MCP endpoint)')
    when 'local' then I18n.t(:label_ai_local, :default => 'Local AI (OpenAI-compatible)')
    end
  end

  # The endpoint answers its model with each reply (see #ask_raw); nothing else
  # in the plugin knows it. nil when the last call reported none.
  def provider_model(_key = provider)
    @last_model.to_s.presence
  end

  # Performs the real call. Raises on failure so callers can report the reason.
  def ask_raw(prompt, system: 'You are an ERPmine/Redmine assistant.')
    key = provider
    raise 'No AI endpoint is configured' unless key

    reply = chat(key, prompt, system)
    @last_model = reply[:model]
    reply[:text]
  end

  # One hand-over point, so both ways in answer the same shape.
  def chat(key, prompt, system, timeout = nil)
    case key
    when PROVIDER_GLOBAL
      timeout ? WktimeAiMcpClient.chat(prompt, :system => system, :timeout => timeout) : WktimeAiMcpClient.chat(prompt, :system => system)
    when PROVIDER_LOCAL
      timeout ? WktimeAiLocalClient.chat(prompt, :system => system, :timeout => timeout) : WktimeAiLocalClient.chat(prompt, :system => system)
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
               :error => 'No AI endpoint is configured. Set the global MCP endpoint or the local endpoint first.' }
    end

    started = Process.clock_gettime(Process::CLOCK_MONOTONIC)
    reply = nil
    error = nil
    thread = Thread.new do
      begin
        reply = WktimeAiBridge.chat(key, prompt, 'You are a connectivity test. Reply briefly.', timeout)
      rescue StandardError => e
        error = "#{e.class}: #{e.message}"
      end
    end
    unless thread.join(timeout)
      thread.kill
      return { :ok => false, :provider => provider_name(key), :model => provider_model(key),
               :error => "Timed out after #{timeout}s" }
    end

    latency = ((Process.clock_gettime(Process::CLOCK_MONOTONIC) - started) * 1000).round
    if error
      { :ok => false, :provider => provider_name(key), :model => provider_model(key), :latency_ms => latency, :error => error }
    else
      @last_model = reply[:model]
      { :ok => true, :provider => provider_name(key), :model => reply[:model], :latency_ms => latency,
        :reply => reply[:text].to_s.strip.truncate(200) }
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

# Serves ERPmine's own numbers as context to whichever AI plugin publishes the
# :ai_context hook. The reverse of the MCP direction: the AI asks, the plugin
# answers, and no plugin is named here.
class WktimeAiContextHook < Redmine::Hook::Listener
  def ai_context(context)
    issue = context[:issue]
    return '' if issue.nil?

    hours = TimeEntry.where(:issue_id => issue.id).sum(:hours).to_f
    hours.positive? ? "Logged ERPmine/TimeEntry hours on issue: #{hours.round(2)}h" : ''
  rescue StandardError
    ''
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
