// Card boards for list pages; each page file calls WkBoard.buildBoard
window.WkBoard = (($) => {
  const lang = document.documentElement.lang || undefined;
  const dateFormat = options => new Intl.DateTimeFormat(lang, options);
  const hash = text => Array.from(text).reduce((sum, char) => sum + char.charCodeAt(0), 0);
  const urlParam = (href, name) => href ? new URL(href, location.href).searchParams.get(name) : null;

  const parseDate = text => {
    const date = /^\d{4}-\d{2}-\d{2}$/.test(text || '') ? new Date(`${text}T00:00:00`) : null;
    return date && !isNaN(date) ? date : null;
  };

  const addDays = (date, count) => {
    const next = new Date(date);
    next.setDate(date.getDate() + count);
    return next;
  };

  const splitValue = text => {
    const match = text.match(/(-?[\d,]*\.?\d+)\s*$/);
    return match ? { unit: text.slice(0, match.index).trim(), number: parseFloat(match[1].replace(/,/g, '')) || 0 } :
      { unit: text, number: 0 };
  };

  const withUnit = (unit, number) => [unit, number.toFixed(2)].filter(Boolean).join(' ');

  const days = (from, to) => {
    const start = parseDate(from), end = parseDate(to);
    return start && end ? Math.round((end - start) / 86400000) + 1 : 0;
  };

  const dayCount = count => new Intl.NumberFormat(lang, { style: 'unit', unit: 'day', unitDisplay: 'long' }).format(count);

  const dateRange = (from, length, to) => {
    const start = parseDate(from);
    const end = parseDate(to) || (start && length !== null ? addDays(start, length) : null);
    if(!start || !end) return '';
    const format = dateFormat({ month: 'short', day: 'numeric' });
    if(end <= start) return format.format(start);
    return format.formatRange ? format.formatRange(start, end) : `${format.format(start)} – ${format.format(end)}`;
  };

  const sumBy = (rows, read) => {
    const values = rows.map(c => splitValue(read(c)));
    const units = new Set(values.map(v => v.unit).filter(Boolean));
    if(units.size > 1) return '';
    return withUnit([...units][0], values.reduce((sum, v) => sum + v.number, 0));
  };

  const isChecked = cell => $(cell).find('svg, img').length > 0;

  // Same order as the theme's colour-code palette (--wk-status-*)
  const PALETTE = ['blue', 'emerald', 'amber', 'red', 'violet', 'cyan', 'pink', 'indigo', 'lime',
    'orange', 'teal', 'fuchsia', 'sky', 'rose', 'purple', 'yellow', 'green', 'slate'];

  const APPROVAL_COLORS = { n: 'blue', s: 'amber', a: 'green', r: 'red', e: 'slate', c: 'slate' };
  const LEAD_COLORS = { n: 'blue', a: 'indigo', ip: 'amber', rc: 'cyan', c: 'green', l: 'red' };

  const statusColor = (code, named = {}) => {
    code = String(code || '');
    const name = PALETTE.includes(named[code.toLowerCase()]) ? named[code.toLowerCase()] :
      PALETTE[(/^\d+$/.test(code) ? +code : hash(code)) % PALETTE.length];
    return `var(--wk-status-${name})`;
  };

  // List table → rows keyed by column
  function readTable(selector, columnKeys = {}){
    const $table = $(selector).first();
    const $rows = $table.children('thead, tbody').children('tr');
    if(!$rows.length) return null;

    let userCols = 0;
    const $ths = $rows.first().children();
    const columns = $ths.map((i, th) => {
      const sort = (urlParam($(th).find('a[href]').attr('href'), 'sort') || '').split(/[,:]/)[0];
      const key = i === $ths.length - 1 ? 'actions' :
        sort === 'user_name' || sort === 'name' ? (userCols++ ? 'supervisor' : 'user') :
        columnKeys[sort || `col${i}`] || sort || `col${i}`;
      return { key, label: $(th).text().trim() };
    }).get();

    const rows = $rows.slice(1).get()
      .filter(row => row.cells.length >= columns.length && !$(row).children('th').length)
      .map(row => {
        const cells = {};
        columns.forEach((col, i) => { cells[col.key] = row.cells[i]; });
        return {
          row,
          cells,
          columns,
          text: key => $(cells[key]).text().replace(/\s+/g, ' ').trim(),
          label: key => (columns.find(c => c.key === key) || {}).label || '',
          linkParam: name => urlParam($(cells.user).find('a[href]').attr('href'), name)
        };
      });

    const $wrap = $table.parent('.autoscroll');
    return { $wrap: $wrap.length ? $wrap : $table, rows };
  }

  const LAYOUTS = {
    approval: ['amount', 'chart', 'foot'],
    record: ['details', 'foot'],
    summary: ['amount', 'tiles', 'foot'],
    document: ['amount', 'details', 'foot']
  };

  const avatar = name => $(`<span class="wk-card__avatar avatar avatar-color-${hash(name) % 8}" aria-hidden="true">`)
    .text(name.split(/\s+/).filter(Boolean).slice(0, 2).map(part => part[0]).join('').toUpperCase());

  const pairList = (className, pairs = []) => {
    const items = pairs.filter(([, value]) => value).map(([label, value, empty]) =>
      $('<div>').append($('<dt>').text(label), $('<dd>').text(value).toggleClass('wk-card__empty', !!empty)));
    return items.length ? $('<dl>', { class: className }).append(items) : null;
  };

  const PARTS = {
    amount: spec => spec.amount || spec.period ? $('<div class="wk-card__amount">').append(
      $('<span class="wk-card__number">').text(spec.amount || '').attr('title', spec.amountTitle || null),
      $('<span class="wk-card__period">').text(spec.period || '')) : null,
    chart: spec => spec.chart,
    details: spec => pairList('wk-card__details', spec.details),
    tiles: spec => pairList('wk-card__tiles', spec.details),
    foot: (spec, c, name) => {
      const $actions = $(c.cells.actions).find('a').clone().each((i, link) => {
        if(link.title) link.setAttribute('aria-label', [link.title, name, spec.actionLabel].filter(Boolean).join(' '));
      });
      if(!spec.by && !$actions.length) return null;
      return $('<div class="wk-card__foot">').append(
        $('<span class="wk-card__by">').text(spec.by || '').attr('title', spec.byTitle || null),
        $('<span class="wk-card__actions">').append($actions));
    }
  };

  function makeCard(c, layout, spec, titleKey){
    const name = c.text(titleKey);
    const $link = $(c.cells[titleKey]).find('a').first();
    const $title = ($link.length ? $link.clone() : $('<span>').text(name)).attr('class', 'wk-card__title');
    const meta = (spec.meta || []).filter(Boolean).map(text => $('<span class="wk-card__meta">').text(text));
    return $('<article>', { class: `wk-card wk-card--${layout}` }).toggleClass('wk-card--muted', !!spec.muted).append(
      $('<div class="wk-card__head">').append(avatar(name), $('<div class="wk-card__who">').append($title, meta)),
      LAYOUTS[layout].map(part => PARTS[part](spec, c, name)));
  }

  const VIEWS = {
    board: { label: 'Board', icon: '<svg viewBox="0 0 24 24" aria-hidden="true"><rect x="3" y="4" width="5" height="16" rx="1.5"/><rect x="9.5" y="4" width="5" height="11" rx="1.5"/><rect x="16" y="4" width="5" height="13" rx="1.5"/></svg>' },
    table: { label: 'Table', icon: '<svg viewBox="0 0 24 24" aria-hidden="true"><path d="M3 5h18M3 12h18M3 19h18"/></svg>' }
  };

  const groupByStatus = (rows, page) => {
    const $options = $(page.statusFilter).find('option').filter((i, o) => o.value && o.value !== 'all');
    const $chosen = $options.filter(':selected');
    const groups = new Map();
    ($chosen.length ? $chosen : $options).each((i, o) => groups.set(o.value, { label: $(o).text().trim(), rows: [] }));
    const byLabel = text => $options.filter((i, o) => $(o).text().trim() === text).val();
    rows.forEach(c => {
      const code = (($(c.cells.status).attr('class') || '').match(/\bcol-status-(\S+)/) || [])[1] || byLabel(c.text('status')) || 'n';
      if(!groups.has(code)) groups.set(code, { label: c.text('status') || code.toUpperCase(), rows: [] });
      groups.get(code).rows.push(c);
    });
    const order = page.statusOrder || [];
    const rank = code => order.includes(code) ? order.indexOf(code) : order.length;
    return [...groups].sort((a, b) => rank(a[0]) - rank(b[0]));
  };

  const statusColumn = ([code, group], page, card) => {
    const total = page.total ? page.total(group.rows) : '';
    return $('<section class="wk-board-col">').attr('aria-label', group.label)
      .css('--col-accent', statusColor(code, page.statusColors))
      .append(
        $('<div class="wk-board-col__head">').append(
          '<span class="wk-board-col__dot"></span>',
          $('<h3 class="wk-board-col__title">').text(group.label),
          $('<span class="wk-board-col__count">').text(group.rows.length),
          total ? $('<span class="wk-board-col__total">').text(total) : null),
        $('<div class="wk-board-col__cards">').append(group.rows.map(card)));
  };

  // Status columns of cards, or a grid when the list has no status
  const buildBoard = page => $(() => {
    if(page.page && !$('body').is(page.page) || page.skip && page.skip()) return;
    const titleKey = page.titleKey || 'user';
    const list = readTable(page.table || '#content table.list.time-entries', page.columns);
    if(!list || !list.rows.length) return;
    const card = c => makeCard(c, page.layout, page.card(c), titleKey);
    const hasStatus = list.rows.some(c => c.cells.status);

    const groups = hasStatus ? groupByStatus(list.rows, page) : [];
    const $board = $('<div class="wk-board">').toggleClass('wk-board--grid', !hasStatus)
      .css('--wk-cols', groups.length || null)
      .append(hasStatus ? groups.map(group => statusColumn(group, page, card)) : list.rows.map(card));

    const $toggle = $('<div class="wk-board-view" role="group" aria-label="View">')
      .append($.map(VIEWS, (view, key) => $(`<button type="button" class="wk-board-view__btn" data-view="${key}">`)
        .html(view.icon).append($('<span>').text(view.label))));
    const $saved = $('#wk-board-view');
    const setView = (view, save) => {
      if(save) $.post($saved.data('url'), { view });
      $board.prop('hidden', view !== 'board');
      list.$wrap.prop('hidden', view === 'board');
      $toggle.children().each((i, button) => button.setAttribute('aria-pressed', button.dataset.view === view));
    };
    $toggle.on('click', 'button', e => setView(e.currentTarget.dataset.view, true));

    const $bar = $('#content .total-hours').first();
    ($bar.length ? $bar : $('<div>').insertBefore(list.$wrap)).addClass('wk-board-bar').append($toggle);
    list.$wrap.addClass('wk-board-source').before($board);
    setView($saved.data('view') === 'table' ? 'table' : 'board');
  });

  // One bar per day, scaled to max
  function barChart({ values, start, max, format = value => value.toFixed(2), label = '' }){
    const first = parseDate(start);
    if(!first || !values.length) return null;
    const narrow = dateFormat({ weekday: 'narrow' });
    const long = dateFormat({ weekday: 'short', month: 'short', day: 'numeric' });
    const scale = Math.max(max || 0, ...values) || 1;

    const titles = values.map((value, i) => `${long.format(addDays(first, i))}: ${format(value)}`);
    const bars = values.map((value, i) => $('<div class="wk-chart__day">').toggleClass('wk-chart__day--empty', !value)
      .attr('title', titles[i])
      .append($('<span class="wk-chart__bar">').css('--value', value / scale),
        $('<span class="wk-chart__label">').text(narrow.format(addDays(first, i)))));

    return $('<figure class="wk-chart" role="img">')
      .attr('aria-label', [label, titles.join(', ')].filter(Boolean).join(': '))
      .append($('<div class="wk-chart__bars">').append(bars));
  }

  return { buildBoard, barChart, splitValue, withUnit, dateRange, dayCount, days, sumBy, isChecked, APPROVAL_COLORS, LEAD_COLORS };
})(jQuery);
