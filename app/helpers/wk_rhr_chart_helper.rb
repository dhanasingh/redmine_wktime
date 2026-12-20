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

  # Line chart with the scraped grid and axis labels. series is
  # [[label, value], ...]; a flat or single point series is still drawn.
  def rhr_trend_chart(title, series)
    series = series.to_a
    height = 220
    left = 48
    right = 588
    top = 12
    bottom = 190
    values = series.map { |_, value| value.to_f }
    max = values.max.to_f
    max = [max, 1.0].max
    part = [%(<figure class="rhr-dc-figure"><svg class="rhr-dc" viewBox="0 0 #{CHART_WIDTH} #{height}" preserveAspectRatio="xMidYMid meet" role="img" aria-label="#{h(title)}"><title>#{h(title)}</title>)]
    5.times do |step|
      y = (bottom - ((bottom - top) * (4 - step) / 4.0)).round(1)
      level = (max * step / 4.0).round
      part << %(<line class="rhr-dc-grid" x1="#{left}" x2="#{right}" y1="#{y}" y2="#{y}"/>)
      part << %(<text class="rhr-dc-axis" x="#{left - 6}" y="#{(y + 4).round(1)}" text-anchor="end">#{number_with_delimiter(level)}</text>)
    end
    step_x = series.size > 1 ? ((right - left).to_f / (series.size - 1)) : 0
    points = []
    series.each_with_index do |(label, value), index|
      x = (left + step_x * index).round(1)
      y = (bottom - ((bottom - top) * (value.to_f / max))).round(1)
      points << "#{x},#{y}"
      part << %(<text class="rhr-dc-axis" x="#{x}" y="#{height - 10}" text-anchor="middle">#{h(label)}</text>)
    end
    part << %(<polyline class="rhr-dc-1" fill="none" points="#{points.join(' ')}" data-tip="#{h(title)}"/>)
    series.each_with_index do |(label, value), index|
      x = (left + step_x * index).round(1)
      y = (bottom - ((bottom - top) * (value.to_f / max))).round(1)
      part << %(<circle class="rhr-dc-1" cx="#{x}" cy="#{y}" r="3" data-tip="#{h(label)}: #{value}"/>)
    end
    part << '</svg>'
    part << %(<details class="rhr-dc-details"><summary>Show data</summary><table class="rhr-table rhr-dc-data"><thead><tr><th scope="col">Period</th><th scope="col">Value</th></tr></thead><tbody>)
    series.each { |label, value| part << %(<tr><th scope="row">#{h(label)}</th><td>#{h(value)}</td></tr>) }
    part << '</tbody></table></details>'
    part << %(<figcaption class="rhr-visually-hidden">#{h(title)}</figcaption></figure>)
    part.join.html_safe
  end

  # Grouped bars with one series per column, drawn per category. categories is
  # the list of row labels, series_names the column heads and rows one value
  # array per category. The "Show data" table carries Category plus one column
  # per series, exactly like the scraped figures.
  def rhr_multi_series_chart(title, categories, series_names, rows)
    categories = categories.to_a
    series_names = series_names.to_a
    rows = rows.to_a
    height = [categories.size * 40 + 24, 96].max
    max = rows.flatten.map { |v| v.to_f }.max.to_f
    max = 1.0 if max <= 0
    parts = [%(<figure class="rhr-dc-figure"><svg class="rhr-dc" viewBox="0 0 #{CHART_WIDTH} #{height}" preserveAspectRatio="xMidYMid meet" role="img" aria-label="#{h(title)}"><title>#{h(title)}</title>)]
    categories.each_with_index do |label, row_index|
      y = 11 + row_index * 40
      parts << %(<text class="rhr-dc-label" x="142" y="#{y + 12}.0" text-anchor="end">#{h(label)}</text>)
      values = rows[row_index] || []
      values.each_with_index do |value, series_index|
        bar_y = y + series_index * 8
        width = (292.5 * (value.to_f / max)).round(1)
        parts << %(<rect class="rhr-dc-#{series_index + 1}" x="150" y="#{bar_y}" width="#{width}" height="6" rx="2" data-tip="#{h(label)} #{h(series_names[series_index])}: #{value}"/>)
      end
    end
    parts << '</svg>'
    heads = ['Category'] + series_names
    parts << %(<details class="rhr-dc-details"><summary>Show data</summary><table class="rhr-table rhr-dc-data"><thead><tr>)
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
end
