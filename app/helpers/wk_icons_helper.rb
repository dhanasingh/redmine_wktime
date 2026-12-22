module WkIconsHelper
  WK_ICONS = {
    :plus      => 'M12 5v14M5 12h14',
    :download  => 'M12 3v12m0 0l-4-4m4 4l4-4M4 20h16',
    :upload    => 'M12 15V3m0 0l-4 4m4-4l4 4M4 20h16',
    :refresh   => 'M20 12a8 8 0 1 1-2.3-5.7M20 4v5h-5',
    :edit      => 'M4 20h4l10-10-4-4L4 16v4z',
    :trash     => 'M4 7h16M9 7V4h6v3M6 7l1 13h10l1-13',
    :search    => 'M11 18a7 7 0 1 1 0-14 7 7 0 0 1 0 14zm9 3l-4.35-4.35',
    :check     => 'M4 12l5 5L20 6',
    :close     => 'M6 6l12 12M18 6L6 18',
    :user      => 'M4 21v-2a5 5 0 0 1 5-5h6a5 5 0 0 1 5 5v2M12 3a4 4 0 1 1 0 8 4 4 0 0 1 0-8z',
    :users     => 'M3 21v-2a4 4 0 0 1 4-4h4a4 4 0 0 1 4 4v2M9 3a4 4 0 1 1 0 8 4 4 0 0 1 0-8zM17 21v-2a4 4 0 0 0-3-3.9M16 3.1a4 4 0 0 1 0 7.8',
    :briefcase => 'M3 8h18v12H3zM8 8V5h8v3M3 13h18',
    :calendar  => 'M4 6h16v15H4zM4 10h16M8 3v4M16 3v4',
    :clock     => 'M12 3a9 9 0 1 1 0 18 9 9 0 0 1 0-18zM12 7v5l3 3',
    :lock      => 'M6 11h12v9H6zM9 11V8a3 3 0 0 1 6 0v3',
    :filter    => 'M3 5h18l-7 8v6l-4-2v-4L3 5z',
    :file      => 'M6 3h8l5 5v13H6zM14 3v5h5',
    :settings  => 'M12 9a3 3 0 1 1 0 6 3 3 0 0 1 0-6zM12 2v3M12 19v3M4.2 4.2l2.1 2.1M17.7 17.7l2.1 2.1M2 12h3M19 12h3M4.2 19.8l2.1-2.1M17.7 6.3l2.1-2.1',
    :more      => 'M5 12h.01M12 12h.01M19 12h.01',
    :chevron   => 'M9 6l6 6-6 6',
    :chart     => 'M4 20h16M7 20V10M12 20V4M17 20v-7'
  }.freeze

  def wk_icon(name, size = 15)
    return ''.html_safe if name.blank?
    path = WK_ICONS[name.to_sym]
    return ''.html_safe if path.blank?
    content_tag(:svg, content_tag(:path, nil, :d => path),
                :xmlns => 'http://www.w3.org/2000/svg', :viewBox => '0 0 24 24',
                :width => size, :height => size, :fill => 'none', :stroke => 'currentColor',
                'stroke-width' => 2, 'stroke-linecap' => 'round', 'stroke-linejoin' => 'round',
                :class => 'wk-ico', 'aria-hidden' => 'true')
  end

  # Themed SVG icon of the rhr sprite, as every scraped page draws it.
  def rhr_icon(name)
    return ''.html_safe if name.blank?
    %(<svg aria-hidden="true" focusable="false" class="rhr-icon"><use href="#rhr-i-#{h(name)}" /></svg>).html_safe
  end

  def wk_btn(label, url, icon: nil, variant: 'default', html_options: {})
    variant_class = variant.to_s == 'default' ? nil : "wk-btn-#{variant}"
    opts = { :class => ["wk-btn", variant_class, html_options[:class]].compact.join(' '), :title => html_options[:title] || label }
    link_to(url, html_options.merge(opts)) do
      safe_join([wk_icon(icon), content_tag(:span, label)].compact)
    end
  end

  def wk_icon_btn(icon, url, title:, variant: 'ghost', html_options: {})
    opts = { :class => ["wk-btn", "wk-btn-#{variant}", "wk-btn-icon", html_options[:class]].compact.join(' '), :title => title, 'aria-label' => title }
    link_to(url, html_options.merge(opts)) { wk_icon(icon, 16) }
  end
end
