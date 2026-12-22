# Server-rendered SVG charts for the HR dashboards, in the scraped rhr-dc
# markup: a horizontal bar chart with its "Show data" table, and a trend chart
# with grid lines and axis labels.
module WkRhrChartHelper
  CHART_WIDTH = 600

  # Horizontal bars. rows is [[label, value], ...]; the longest bar fills the
  # plot width, every bar is a rect.rhr-dc-1 with a data-tip and its value text.
  def rhr_bar_chart(title, rows, value_heading = 'Value')
    rows = rows.to_a
    label_width = 142
    plot_left = label_width + 8
    plot_width = 292.5
    row_height = 26
    height = [rows.size * row_height + 24, 76].max
    max = rows.map { |_, value| value.to_f }.max.to_f
    max = 1.0 if max <= 0
    parts = []
    parts << %(<figure class="rhr-dc-figure"><svg class="rhr-dc" viewBox="0 0 #{CHART_WIDTH} #{height}" preserveAspectRatio="xMidYMid meet" role="img" aria-label="#{h(title)}"><title>#{h(title)}</title>)
    rows.each_with_index do |(label, value), index|
      y = 11 + index * row_height
      width = (plot_width * (value.to_f / max)).round(1)
      parts << %(<text class="rhr-dc-label" x="#{label_width}" y="#{y + 12}.0" text-anchor="end">#{h(label)}</text>)
      parts << %(<rect class="rhr-dc-1" x="#{plot_left}" y="#{y}" width="#{width}" height="16" rx="2" data-tip="#{h(label)}: #{value}"/>)
      parts << %(<text class="rhr-dc-value" x="#{(plot_left + width + 4).round(1)}" y="#{y + 12}.0">#{h(value)}</text>)
    end
    parts << '</svg>'
    parts << %(<details class="rhr-dc-details"><summary>Show data</summary><table class="rhr-table rhr-dc-data"><thead><tr><th scope="col">Category</th><th scope="col">#{h(value_heading)}</th></tr></thead><tbody>)
    rows.each { |label, value| parts << %(<tr><th scope="row">#{h(label)}</th><td>#{h(value)}</td></tr>) }
    parts << '</tbody></table></details>'
    parts << %(<figcaption class="rhr-visually-hidden">#{h(title)}</figcaption></figure>)
    parts.join.html_safe
  end

  # Paired horizontal bars of the leave balance card: available and used per
  # leave type, in the scraped rhr-dc markup (legend + "Show data" table).
  def rhr_leave_balance_chart(title, rows)
    rows = rows.to_a
    row_height = 58
    label_width = 142
    plot_left = 150
    plot_width = 468
    height = [rows.size * row_height, row_height].max
    max = rows.map { |_, available, used| available.to_f + used.to_f }.max.to_f
    max = 1.0 if max <= 0
    parts = [%(<figure class="rhr-dc-figure"><svg class="rhr-dc" viewBox="0 0 #{CHART_WIDTH} #{height}" preserveAspectRatio="xMidYMid meet" role="img" aria-label="#{h(title)}"><title>#{h(title)}</title>)]
    rows.each_with_index do |(label, available, used), index|
      base = index * row_height
      available_width = (plot_width * (available.to_f / max)).round(1)
      used_width = (plot_width * (used.to_f / max)).round(1)
      parts << %(<text class="rhr-dc-label" x="#{label_width}" y="#{base + 27}.0" text-anchor="end">#{h(label)}</text>)
      parts << %(<rect class="rhr-dc-1" x="#{plot_left}" y="#{base + 11}" width="#{available_width}" height="10" rx="2" data-tip="Available · #{h(label)}: #{h(available)}"/>)
      parts << %(<rect class="rhr-dc-2" x="#{plot_left}" y="#{base + 23}" width="#{used_width}" height="10" rx="2" data-tip="Used · #{h(label)}: #{h(used)}"/>)
    end
    parts << '</svg>'
    parts << %(<ul class="rhr-dc-legend"><li><span class="rhr-dc-swatch rhr-dc-1"></span>#{h(I18n.t(:label_wk_dash_available))}</li><li><span class="rhr-dc-swatch rhr-dc-2"></span>#{h(I18n.t(:label_wk_dash_used))}</li></ul>)
    parts << %(<details class="rhr-dc-details"><summary>#{h(I18n.t(:label_wk_show_data))}</summary><table class="rhr-table rhr-dc-data"><thead><tr><th scope="col">#{h(I18n.t(:label_wk_dash_category))}</th><th scope="col">#{h(I18n.t(:label_wk_dash_available))}</th><th scope="col">#{h(I18n.t(:label_wk_dash_used))}</th></tr></thead><tbody>)
    rows.each do |label, available, used|
      parts << %(<tr><th scope="row">#{h(label)}</th><td>#{h(available)}</td><td>#{h(used)}</td></tr>)
    end
    parts << '</tbody></table></details>'
    parts << %(<figcaption class="rhr-visually-hidden">#{h(title)}</figcaption></figure>)
    parts.join.html_safe
  end

  # Line chart with the scraped grid and axis labels. series is
  # [[label, value], ...]; a flat or single point series is still drawn.
  def rhr_trend_chart(title, series)
    series = series.to_a
    rhr_multi_series_chart(title, series.map { |label, _value| label }, [title], series.map { |_label, value| [value] }, false)
  end

  # One line per series with its area, dots and data table, in the scraped
  # trend markup: grid lines, y axis ticks, x axis labels, legend and the
  # "Show data" table carrying Category plus one column per series.
  def rhr_multi_series_chart(title, categories, series_names, rows, legend = true, area = true)
    categories = categories.to_a
    series_names = series_names.to_a
    rows = rows.to_a
    height = 220
    left = 48
    right = 588
    top = 12
    bottom = 190
    values = rows.flatten.map { |value| value.to_f }
    max = values.max.to_f
    max = 1.0 if max <= 0
    parts = [%(<figure class="rhr-dc-figure"><svg class="rhr-dc" viewBox="0 0 #{CHART_WIDTH} #{height}" preserveAspectRatio="xMidYMid meet" role="img" aria-label="#{h(title)}"><title>#{h(title)}</title>)]
    5.times do |step|
      y = (bottom - ((bottom - top) * (4 - step) / 4.0)).round(1)
      level = (max * step / 4.0).round
      parts << %(<line class="rhr-dc-grid" x1="#{left}" x2="#{right}" y1="#{y}" y2="#{y}"/>)
      parts << %(<text class="rhr-dc-axis" x="42" y="#{y + 4}" text-anchor="end">#{number_with_delimiter(level)}</text>)
    end
    step_x = categories.size > 1 ? ((right - left).to_f / (categories.size - 1)) : 0
    xs = categories.each_index.map { |index| (left + step_x * index).round(1) }
    categories.each_with_index do |label, index|
      next unless index.even? || index == categories.size - 1
      parts << %(<text class="rhr-dc-axis" x="#{xs[index]}" y="210" text-anchor="middle">#{h(label)}</text>)
    end
    series_names.each_with_index do |name, series_index|
      points = xs.each_with_index.map do |x, index|
        value = (rows[index] || [])[series_index].to_f
        [x, (bottom - ((bottom - top) * (value / max))).round(1), (rows[index] || [])[series_index]]
      end
      if area
        fill = ["#{left}.0,#{bottom}"] + points.map { |x, y, _v| "#{x},#{y}" } + ["#{right}.0,#{bottom}"]
        parts << %(<polygon class="rhr-dc-#{series_index + 1} rhr-dc-area" points="#{fill.join(' ')}"/>)
      end
      parts << %(<polyline class="rhr-dc-#{series_index + 1} rhr-dc-line" fill="none" points="#{points.map { |x, y, _v| "#{x},#{y}" }.join(' ')}"/>)
      points.each_with_index do |(x, y, value), index|
        parts << %(<circle class="rhr-dc-#{series_index + 1} rhr-dc-dot" cx="#{x}" cy="#{y}" r="3.5" data-tip="#{h(name)} · #{h(categories[index])}: #{h(value)}"/>)
      end
    end
    parts << '</svg>'
    if legend && series_names.size > 1
      parts << %(<ul class="rhr-dc-legend">)
      series_names.each_with_index do |name, index|
        parts << %(<li><span class="rhr-dc-swatch rhr-dc-#{index + 1}"></span>#{h(name)}</li>)
      end
      parts << '</ul>'
    end
    heads = ['Category'] + series_names
    parts << %(<details class="rhr-dc-details"><summary>#{h(I18n.t(:label_wk_show_data))}</summary><table class="rhr-table rhr-dc-data"><thead><tr>)
    heads.each { |head| parts << %(<th scope="col">#{h(head)}</th>) }
    parts << '</tr></thead><tbody>'
    categories.each_with_index do |label, index|
      parts << %(<tr><th scope="row">#{h(label)}</th>)
      (rows[index] || []).each { |value| parts << %(<td>#{h(value)}</td>) }
      parts << '</tr>'
    end
    parts << '</tbody></table></details>'
    parts << %(<figcaption class="rhr-visually-hidden">#{h(title)}</figcaption></figure>)
    parts.join.html_safe
  end

  # Stacked horizontal bars: one row per employee, the series stacked left to
  # right (allocated, over capacity, free, on leave) with the row total.
  def rhr_stacked_bar_chart(title, categories, series_names, rows)
    categories = categories.to_a
    series_names = series_names.to_a
    rows = rows.to_a
    row_height = 26
    height = [categories.size * row_height + 24, 76].max
    plot_width = 468.0
    max = rows.map { |row| row.map { |value| value.to_f }.sum }.max.to_f
    max = 1.0 if max <= 0
    parts = [%(<figure class="rhr-dc-figure"><svg class="rhr-dc" viewBox="0 0 #{CHART_WIDTH} #{height}" preserveAspectRatio="xMidYMid meet" role="img" aria-label="#{h(title)}"><title>#{h(title)}</title>)]
    categories.each_with_index do |label, index|
      y = 11 + index * row_height
      values = (rows[index] || []).map { |value| value.to_f }
      parts << %(<text class="rhr-dc-label" x="142" y="#{y + 12}.0" text-anchor="end">#{h(label)}</text>)
      offset = 150.0
      values.each_with_index do |value, series_index|
        width = (plot_width * (value / max)).round(1)
        parts << %(<rect class="rhr-dc-#{series_index + 1}" x="#{offset.round(1)}" y="#{y}" width="#{width}" height="16" rx="2" data-tip="#{h(series_names[series_index])} · #{h(label)}: #{h(values[series_index])}"/>)
        offset += width
      end
      parts << %(<text class="rhr-dc-value" x="#{(offset + 6).round(1)}" y="#{y + 12}.0">#{h(values.sum.round(0))}</text>)
    end
    parts << '</svg>'
    parts << %(<ul class="rhr-dc-legend">)
    series_names.each_with_index { |name, index| parts << %(<li><span class="rhr-dc-swatch rhr-dc-#{index + 1}"></span>#{h(name)}</li>) }
    parts << '</ul>'
    heads = ['Category'] + series_names
    parts << %(<details class="rhr-dc-details"><summary>#{h(I18n.t(:label_wk_show_data))}</summary><table class="rhr-table rhr-dc-data"><thead><tr>)
    heads.each { |head| parts << %(<th scope="col">#{h(head)}</th>) }
    parts << '</tr></thead><tbody>'
    categories.each_with_index do |label, index|
      parts << %(<tr><th scope="row">#{h(label)}</th>)
      (rows[index] || []).each { |value| parts << %(<td>#{h(value)}</td>) }
      parts << '</tr>'
    end
    parts << '</tbody></table></details>'
    parts << %(<figcaption class="rhr-visually-hidden">#{h(title)}</figcaption></figure>)
    parts.join.html_safe
  end

  # Grouped horizontal bars of the scraped expense chart: one row per month,
  # one rect per status in the same row, plus the legend and the data table.
  def rhr_grouped_bar_chart(title, categories, series_names, rows, values = true)
    categories = categories.to_a
    series_names = series_names.to_a
    rows = rows.to_a
    row_height = 26
    height = [categories.size * row_height + 24, 76].max
    max = rows.map { |row| row.map { |value| value.to_f }.sum }.max.to_f
    max = 1.0 if max <= 0
    parts = [%(<figure class="rhr-dc-figure"><svg class="rhr-dc" viewBox="0 0 #{CHART_WIDTH} #{height}" preserveAspectRatio="xMidYMid meet" role="img" aria-label="#{h(title)}"><title>#{h(title)}</title>)]
    categories.each_with_index do |label, index|
      y = 11 + index * row_height
      row_values = (rows[index] || []).map { |value| value.to_f }
      parts << %(<text class="rhr-dc-label" x="142" y="#{y + 12}.0" text-anchor="end">#{h(label)}</text>)
      series_names.each_index do |series_index|
        width = (plot = 390.0) * (row_values[series_index].to_f / max)
        parts << %(<rect class="rhr-dc-#{series_index + 1}" x="150.0" y="#{y}" width="#{width.round(1)}" height="16" rx="2" data-tip="#{h(series_names[series_index])} · #{h(label)}: #{h(row_values[series_index])}"/>)
      end
      parts << %(<text class="rhr-dc-value" x="#{(150 + 6).to_f}" y="#{y + 12}.0">#{h(row_values.sum.round(0))}</text>) if values
    end
    parts << '</svg>'
    parts << %(<ul class="rhr-dc-legend">)
    series_names.each_with_index { |name, index| parts << %(<li><span class="rhr-dc-swatch rhr-dc-#{index + 1}"></span>#{h(name)}</li>) }
    parts << '</ul>'
    heads = ['Category'] + series_names
    parts << %(<details class="rhr-dc-details"><summary>#{h(I18n.t(:label_wk_show_data))}</summary><table class="rhr-table rhr-dc-data"><thead><tr>)
    heads.each { |head| parts << %(<th scope="col">#{h(head)}</th>) }
    parts << '</tr></thead><tbody>'
    categories.each_with_index do |label, index|
      parts << %(<tr><th scope="row">#{h(label)}</th>)
      (rows[index] || []).each { |value| parts << %(<td>#{h(value)}</td>) }
      parts << '</tr>'
    end
    parts << '</tbody></table></details>'
    parts << %(<figcaption class="rhr-visually-hidden">#{h(title)}</figcaption></figure>)
    parts.join.html_safe
  end

  # Donut chart with its legend list and "Show data" table, as the scrap draws
  # the candidate sources and employment status widgets.
  def rhr_donut_chart(title, rows, value_heading = 'Value')
    rows = rows.to_a
    total = rows.sum { |_, value| value.to_f }
    circumference = 2 * Math::PI * 60
    parts = []
    parts << %(<figure class="rhr-dc-figure"><div class="rhr-dc-donut-wrap"><svg class="rhr-dc rhr-dc--donut" viewBox="0 0 180 180" role="img" aria-label="#{h(title)}"><title>#{h(title)}</title><circle class="rhr-dc-track" cx="90" cy="90" r="60" fill="none" stroke-width="26"/>)
    offset = 0.0
    rows.each_with_index do |(label, value), index|
      share = total.zero? ? 0.0 : value.to_f * 100 / total
      length = circumference * share / 100
      parts << %(<circle class="rhr-dc-#{index + 1} rhr-dc-seg" cx="90" cy="90" r="60" fill="none" stroke-width="26" stroke-dasharray="#{length.round(1)} #{(circumference - length).round(2)}" stroke-dashoffset="-#{offset.round(2)}" transform="rotate(-90 90 90)" data-tip="#{h(label)}: #{h(value)} (#{share.round(1)}%)"/>)
      offset += length
    end
    parts << %(<text class="rhr-dc-total" x="90" y="94" text-anchor="middle">#{h(total.to_i)}</text></svg>)
    parts << %(<ul class="rhr-dc-legend rhr-dc-legend--list">)
    rows.each_with_index do |(label, value), index|
      share = total.zero? ? 0.0 : value.to_f * 100 / total
      parts << %(<li><span class="rhr-dc-swatch rhr-dc-#{index + 1}"></span>#{h(label)} <strong>#{h(value)}</strong> <span class="rhr-muted">#{share.round(1)}%</span></li>)
    end
    parts << '</ul></div>'
    parts << %(<details class="rhr-dc-details"><summary>Show data</summary><table class="rhr-table rhr-dc-data"><thead><tr><th scope="col">Category</th><th scope="col">#{h(value_heading)}</th></tr></thead><tbody>)
    rows.each { |label, value| parts << %(<tr><th scope="row">#{h(label)}</th><td>#{h(value)}</td></tr>) }
    parts << '</tbody></table></details>'
    parts << %(<figcaption class="rhr-visually-hidden">#{h(title)}</figcaption></figure>)
    parts.join.html_safe
  end

  # Pipeline funnel: one bar per stage, width relative to the first stage.
  def rhr_funnel(title, rows)
    rows = rows.to_a
    first = rows.map { |_, value| value.to_f }.first.to_f
    parts = [%(<ol class="rhr-dc-funnel" aria-label="#{h(title)}">)]
    rows.each_with_index do |(label, value), index|
      width = first <= 0 ? 0.0 : (value.to_f * 100 / first)
      share = first <= 0 ? 0.0 : (value.to_f * 100 / first)
      suffix = index.zero? ? '' : %( · #{share.round(1)}%)
      parts << %(<li><span class="rhr-dc-funnel-label">#{h(label)}</span><span class="rhr-dc-funnel-bar"><span class="rhr-dc-#{index + 1}" style="width:#{width.round(1)}%" data-tip="#{h(label)}: #{h(value)}"></span></span><span class="rhr-dc-funnel-value">#{h(value)}<span class="rhr-muted">#{suffix}</span></span></li>)
    end
    parts << '</ol>'
    parts.join.html_safe
  end

  # Task list of the dashboards: one linked line per item.
  def rhr_task_list(rows)
    rows = rows.to_a
    return %(<div class="rhr-dash-state"><p>#{h(I18n.t(:label_wk_nothing_to_review))}</p></div>).html_safe if rows.empty?
    parts = [%(<ul class="rhr-dash-tasks">)]
    rows.each do |row|
      text, url = row.is_a?(Array) ? row : [row.to_s, nil]
      body = url.present? ? link_to(text, url) : h(text)
      parts << %(<li class=""><span>#{body}</span></li>)
    end
    parts << '</ul>'
    parts.join.html_safe
  end

  # Calendar list of the dashboards: date badge plus one item per event, in the
  # scraped rhr-dash-calendar markup. items: [{ :date, :title, :kind, :url }]
  def rhr_dash_calendar(items, empty_message = nil)
    items = items.to_a
    return rhr_dash_state(empty_message || I18n.t(:label_wk_nothing_to_show)) if items.empty?
    parts = [%(<ul class="rhr-dash-calendar">)]
    items.each do |item|
      date = item[:date].to_date
      kind = item[:kind].to_s
      css = ['rhr-dash-cal-item']
      css << "rhr-dash-cal-item--#{kind}" if kind.present?
      body = item[:url].present? ? %(<a href="#{h(item[:url])}">#{h(item[:title])}</a>) : h(item[:title])
      parts << %(<li><span class="rhr-dash-cal-date" aria-hidden="true"><span>#{date.day}</span><small>#{date.strftime('%b')}</small></span> <span><span class="rhr-visually-hidden">#{date.strftime('%m/%d/%Y')}: </span> <span class="#{css.join(' ')}">#{body}</span></span></li>)
    end
    parts << '</ul>'
    parts.join.html_safe
  end

  # Timeline of the audit style cards: time plus the action line.
  # rows: [{ :at, :action, :employee, :actor }]
  def rhr_dash_timeline(rows, empty_message = nil)
    rows = rows.to_a
    return rhr_dash_state(empty_message || I18n.t(:label_wk_nothing_to_show)) if rows.empty?
    parts = [%(<ol class="rhr-dash-timeline">)]
    rows.each do |row|
      at = row[:at]
      line = h(row[:action].to_s)
      line += " · <strong>#{h(row[:employee])}</strong>" if row[:employee].present?
      line += %( <span class="rhr-small rhr-muted">(#{h(row[:actor])})</span>) if row[:actor].present?
      parts << %(<li><time datetime="#{at.respond_to?(:utc) ? at.utc.iso8601 : h(at)}" class="rhr-small rhr-muted">#{at.respond_to?(:strftime) ? at.strftime('%m/%d/%Y') : h(at)}</time> <span>#{line}</span></li>)
    end
    parts << '</ol>'
    parts.join.html_safe
  end

  # Linked list of the dashboards (rhr-dash-links).
  def rhr_dash_links(rows)
    rows = rows.to_a
    return ''.html_safe if rows.empty?
    parts = [%(<ul class="rhr-dash-links">)]
    rows.each { |text, url| parts << %(<li><a href="#{h(url)}">#{h(text)}</a></li>) }
    parts << '</ul>'
    parts.join.html_safe
  end

  # Empty / small-sample state block.
  def rhr_dash_state(message, icon = nil)
    parts = [%(<div class="rhr-dash-state">)]
    parts << %(<svg aria-hidden="true" focusable="false" class="rhr-icon"><use href="#rhr-i-#{h(icon)}" /></svg>) if icon.present?
    parts << %(<p>#{h(message)}</p></div>)
    parts.join.html_safe
  end

  # Progress list: name, done/total with the percentage and a bar.
  def rhr_progress_list(title, rows)
    rows = rows.to_a
    return rhr_dash_state(I18n.t(:label_wk_no_active_review_cycle)) if rows.empty?
    parts = [%(<ul class="rhr-dc-progress-list" aria-label="#{h(title)}">)]
    rows.each do |name, done, total|
      percent = total.to_i.zero? ? 0 : (done.to_i * 100 / total.to_i)
      parts << %(<li><div class="rhr-dc-progress-head"><span>#{h(name)}</span><span>#{h(done)} / #{h(total)} · #{percent}%</span></div><div class="rhr-dc-progress" role="progressbar" aria-valuemin="0" aria-valuemax="100" aria-valuenow="#{percent}" aria-label="#{h(name)}"><span class="rhr-dc-1 rhr-dc-fill" style="width:#{percent}%"></span></div></li>)
    end
    parts << '</ul>'
    parts.join.html_safe
  end

  # Cell band of the workforce availability calendar: free capacity rounded to
  # the scrap scale, an empty cell on a day nobody works and the leave band on
  # a day with somebody on leave.
  def wf_heat_class(free, on_leave)
    return 'rwf-h-off' if free.nil?
    return 'rwf-h-4' if free.to_f <= 0
    return 'rwf-h-leave' if on_leave.to_i.positive?
    return 'rwf-h-1' if free.to_f >= 50
    return 'rwf-h-2' if free.to_f >= 20
    'rwf-h-3'
  end
end
