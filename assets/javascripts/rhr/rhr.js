/* RedmineKit HR - small progressive enhancements. Original work; no
 * third-party libraries. Every page works without this script. */
(function () {
  'use strict';

  var RedmineHr = window.RedmineHr = window.RedmineHr || {};
  var THEME_KEY = 'rhr-theme';

  function storageGet(key) {
    try { return window.localStorage.getItem(key); } catch (e) { return null; }
  }
  function storageSet(key, value) {
    try { window.localStorage.setItem(key, value); } catch (e) { /* storage unavailable */ }
  }

  // --- theme -----------------------------------------------------------------
  RedmineHr.applyTheme = function (theme) {
    if (['light', 'dark', 'system'].indexOf(theme) < 0) theme = 'light';
    document.querySelectorAll('.rhr-app').forEach(function (app) { app.setAttribute('data-theme', theme); });
    document.querySelectorAll('[data-rhr-theme]').forEach(function (btn) {
      btn.setAttribute('aria-pressed', btn.getAttribute('data-rhr-theme') === theme ? 'true' : 'false');
    });
  };

  function initTheme() {
    RedmineHr.applyTheme(storageGet(THEME_KEY) || 'light');
    document.addEventListener('click', function (event) {
      var btn = event.target.closest('[data-rhr-theme]');
      if (!btn) return;
      var theme = btn.getAttribute('data-rhr-theme');
      storageSet(THEME_KEY, theme);
      RedmineHr.applyTheme(theme);
    });
  }

  // --- mobile navigation ----------------------------------------------------------
  function initNav() {
    document.addEventListener('click', function (event) {
      var toggle = event.target.closest('[data-rhr-nav-toggle]');
      if (!toggle) return;
      var sidebar = toggle.closest('.rhr-sidebar');
      var open = !sidebar.classList.contains('rhr-nav-open');
      sidebar.classList.toggle('rhr-nav-open', open);
      toggle.setAttribute('aria-expanded', open ? 'true' : 'false');
    });
  }

  // --- top navigation: keep the selected tab in view -------------------------------
  // Redmine's tab strip hides the leading tabs with the < button when the row
  // overflows, and never moves the window to the selected tab: on a page whose
  // tab sits past the right edge nothing is highlighted. After the core
  // displayTabsButtons ran, step the window until the selected tab fits.
  function revealSelectedHrTab() {
    var tabs = document.getElementById('rhr-hr-tabs');
    if (!tabs) return;
    var active = tabs.querySelector('a[aria-current="page"], a.selected');
    var buttons = tabs.querySelector('.tabs-buttons');
    if (!active || !buttons) return;
    var left = tabs.querySelector('button.tab-left');
    var right = tabs.querySelector('button.tab-right');
    if (!left || !right) return;
    if (typeof window.moveTabLeft !== 'function' || typeof window.moveTabRight !== 'function') return;

    var guard = 0;
    while (guard < 200) {
      guard += 1;
      var box = active.getBoundingClientRect();
      if (box.width === 0) {            // hidden by a previous step: walk back
        if (left.classList.contains('disabled')) break;
        window.moveTabLeft(left);
        continue;
      }
      var limit = tabs.getBoundingClientRect().right - (buttons.offsetWidth || 0);
      if (box.right <= limit) break;
      if (right.classList.contains('disabled')) break;
      window.moveTabRight(right);
    }
    if (typeof window.displayTabsButtons === 'function') window.displayTabsButtons();
  }

  function initTabReveal() {
    revealSelectedHrTab();
    // Core builds the strip in its own ready handler (setupTabs); repeat once the
    // run loop is done so the arrows and their disabled state are already there.
    window.setTimeout(revealSelectedHrTab, 0);
    // Core rescales the strip on resize (displayTabsButtons), so repeat after it.
    window.addEventListener('resize', function () { window.setTimeout(revealSelectedHrTab, 0); });
  }

  // --- tabs: arrow keys move between tab links ---------------------------------------
  function initTabs() {
    document.addEventListener('keydown', function (event) {
      var link = event.target.closest('.rhr-tabs a');
      if (!link || (event.key !== 'ArrowRight' && event.key !== 'ArrowLeft')) return;
      var links = Array.prototype.slice.call(link.parentNode.querySelectorAll('a'));
      var i = links.indexOf(link) + (event.key === 'ArrowRight' ? 1 : -1);
      if (i < 0) i = links.length - 1;
      if (i >= links.length) i = 0;
      links[i].focus();
      event.preventDefault();
    });
  }

  // --- selects that submit their form on change (with a visible submit fallback) ------
  function initAutosubmit() {
    document.addEventListener('change', function (event) {
      var el = event.target.closest('[data-rhr-autosubmit]');
      if (el && el.form) el.form.requestSubmit ? el.form.requestSubmit() : el.form.submit();
    });
  }

  // --- conditional fields: [data-rhr-show-when="selectId:value1,value2"] --------------
  function updateConditional() {
    document.querySelectorAll('[data-rhr-show-when]').forEach(function (el) {
      var spec = el.getAttribute('data-rhr-show-when').split(':');
      var source = document.getElementById(spec[0]);
      if (!source) return;
      var show = spec[1].split(',').indexOf(source.value) >= 0;
      el.hidden = !show;
      el.querySelectorAll('select, input').forEach(function (input) { input.disabled = !show; });
    });
  }
  function initConditional() {
    updateConditional();
    document.addEventListener('change', updateConditional);
  }

  // --- employee picker: accessible combobox backed by the autocomplete endpoint --------
  function initPicker(wrapper) {
    var input = wrapper.querySelector('input[type="text"]');
    var hidden = wrapper.querySelector('input[type="hidden"]');
    var list = wrapper.querySelector('.rhr-picker-list');
    var url = wrapper.getAttribute('data-rhr-picker');
    var items = [];
    var active = -1;
    var timer = null;
    var seq = 0;

    function close() {
      list.hidden = true;
      input.setAttribute('aria-expanded', 'false');
      input.removeAttribute('aria-activedescendant');
      active = -1;
    }
    function select(item) {
      hidden.value = item.id;
      input.value = item.label;
      close();
      if (wrapper.hasAttribute('data-rhr-prefill')) prefill(item);
    }
    // New employee from a Redmine user: fill empty name and e-mail fields.
    function prefill(item) {
      var form = wrapper.closest('form');
      if (!form) return;
      [['employee[first_name]', item.firstname], ['employee[last_name]', item.lastname],
       ['employee[work_email]', item.mail]].forEach(function (pair) {
        var field = form.querySelector('[name="' + pair[0] + '"]');
        if (field && !field.value && pair[1]) {
          field.value = pair[1];
          field.dispatchEvent(new Event('input', { bubbles: true }));
        }
      });
    }
    function highlight(i) {
      var nodes = list.querySelectorAll('li');
      nodes.forEach(function (n, k) { n.setAttribute('aria-selected', k === i ? 'true' : 'false'); });
      active = i;
      if (nodes[i]) input.setAttribute('aria-activedescendant', nodes[i].id);
    }
    function render() {
      list.innerHTML = '';
      items.forEach(function (item, i) {
        var li = document.createElement('li');
        li.id = input.id + '-opt-' + i;
        li.setAttribute('role', 'option');
        li.textContent = item.label;
        li.addEventListener('mousedown', function (e) { e.preventDefault(); select(item); });
        list.appendChild(li);
      });
      list.hidden = items.length === 0;
      input.setAttribute('aria-expanded', items.length ? 'true' : 'false');
    }
    function search() {
      var term = input.value.trim();
      var mine = ++seq;
      if (term.length < 2) { items = []; render(); return; }
      fetch(url + '?q=' + encodeURIComponent(term), { credentials: 'same-origin', headers: { 'Accept': 'application/json' } })
        .then(function (r) { return r.ok ? r.json() : []; })
        .then(function (data) { if (mine === seq) { items = data; render(); } })
        .catch(function () { items = []; render(); });
    }
    input.addEventListener('input', function () {
      hidden.value = '';
      clearTimeout(timer);
      timer = setTimeout(search, 200);
    });
    input.addEventListener('keydown', function (e) {
      if (list.hidden) return;
      if (e.key === 'ArrowDown') { highlight(Math.min(active + 1, items.length - 1)); e.preventDefault(); }
      else if (e.key === 'ArrowUp') { highlight(Math.max(active - 1, 0)); e.preventDefault(); }
      else if (e.key === 'Enter' && active >= 0) { select(items[active]); e.preventDefault(); }
      else if (e.key === 'Escape') { close(); }
    });
    input.addEventListener('blur', function () { setTimeout(close, 150); });
  }

  // --- searchable multi-select: <select multiple data-rhr-multiselect> ------------------
  // Progressive enhancement: the native select stays in the form (hidden) and
  // keeps the selection, so the server sees the same parameters. Chips show
  // the choice; a combobox filters the options (listbox, multi-select).
  // Texts come from data attributes (translated in the view).
  var msCount = 0;
  function normalize(text) {
    var t = String(text || '').toLowerCase();
    return t.normalize ? t.normalize('NFD').replace(/[\u0300-\u036f]/g, '') : t;
  }
  function initMultiSelect(select) {
    if (select.getAttribute('data-rhr-ms-ready')) return;
    select.setAttribute('data-rhr-ms-ready', '1');
    var uid = 'rhr-ms-' + (++msCount);
    var texts = {
      search: select.getAttribute('data-rhr-ms-search') || '',
      none: select.getAttribute('data-rhr-ms-none') || '',
      remove: select.getAttribute('data-rhr-ms-remove') || 'Remove'
    };
    var options = Array.prototype.slice.call(select.options);
    var wrapper = document.createElement('div');
    wrapper.className = 'rhr-ms';
    var box = document.createElement('div');
    box.className = 'rhr-ms-box';
    var chips = document.createElement('ul');
    chips.className = 'rhr-ms-chips';
    var input = document.createElement('input');
    input.type = 'text';
    input.id = uid + '-input';
    input.className = 'rhr-ms-input';
    input.setAttribute('role', 'combobox');
    input.setAttribute('aria-autocomplete', 'list');
    input.setAttribute('aria-expanded', 'false');
    input.setAttribute('aria-controls', uid + '-list');
    input.setAttribute('autocomplete', 'off');
    input.placeholder = texts.search;
    var list = document.createElement('ul');
    list.id = uid + '-list';
    list.className = 'rhr-picker-list rhr-ms-list';
    list.setAttribute('role', 'listbox');
    list.setAttribute('aria-multiselectable', 'true');
    list.hidden = true;
    box.appendChild(chips);
    box.appendChild(input);
    wrapper.appendChild(box);
    wrapper.appendChild(list);
    select.parentNode.insertBefore(wrapper, select.nextSibling);
    select.hidden = true;
    select.setAttribute('aria-hidden', 'true');
    select.tabIndex = -1;
    // The field label now names the search box.
    if (select.id) {
      var label = document.querySelector('label[for="' + select.id + '"]');
      if (label) { label.htmlFor = input.id; label.id = label.id || uid + '-label'; list.setAttribute('aria-labelledby', label.id); }
    }
    var shown = [];
    var active = -1;
    function clean(option) { return option.text.replace(/^(\u2014\s*)+/, '').trim(); }

    function renderChips() {
      chips.innerHTML = '';
      options.forEach(function (option) {
        if (!option.selected) return;
        var li = document.createElement('li');
        li.className = 'rhr-ms-chip';
        var span = document.createElement('span');
        span.textContent = clean(option);
        var btn = document.createElement('button');
        btn.type = 'button';
        btn.className = 'rhr-ms-remove';
        btn.setAttribute('aria-label', texts.remove + ': ' + clean(option));
        btn.textContent = '\u00d7';
        btn.addEventListener('click', function () { toggle(option); input.focus(); });
        li.appendChild(span);
        li.appendChild(btn);
        chips.appendChild(li);
      });
    }
    function renderList() {
      var term = normalize(input.value.trim());
      shown = options.filter(function (o) { return !term || normalize(o.text).indexOf(term) !== -1; });
      list.innerHTML = '';
      if (!shown.length) {
        var empty = document.createElement('li');
        empty.className = 'rhr-ms-empty';
        empty.textContent = texts.none;
        list.appendChild(empty);
      }
      shown.forEach(function (option, i) {
        var li = document.createElement('li');
        li.id = uid + '-opt-' + i;
        li.setAttribute('role', 'option');
        li.setAttribute('aria-selected', option.selected ? 'true' : 'false');
        li.className = 'rhr-ms-option' + (i === active ? ' rhr-ms-option--active' : '');
        li.textContent = option.text;
        li.addEventListener('mousedown', function (e) { e.preventDefault(); toggle(option); });
        list.appendChild(li);
      });
      if (active >= 0 && shown[active]) input.setAttribute('aria-activedescendant', uid + '-opt-' + active);
      else input.removeAttribute('aria-activedescendant');
    }
    function open() {
      list.hidden = false;
      input.setAttribute('aria-expanded', 'true');
      renderList();
    }
    function close() {
      list.hidden = true;
      active = -1;
      input.setAttribute('aria-expanded', 'false');
      input.removeAttribute('aria-activedescendant');
    }
    function toggle(option) {
      option.selected = !option.selected;
      select.dispatchEvent(new Event('change', { bubbles: true }));
      renderChips();
      if (!list.hidden) renderList();
    }
    function move(step) {
      if (list.hidden) open();
      if (!shown.length) return;
      active = active < 0 ? (step > 0 ? 0 : shown.length - 1) : Math.max(0, Math.min(shown.length - 1, active + step));
      renderList();
      var node = document.getElementById(uid + '-opt-' + active);
      if (node && node.scrollIntoView) node.scrollIntoView({ block: 'nearest' });
    }
    input.addEventListener('focus', open);
    input.addEventListener('input', function () {
      open();                              // filters the options
      active = shown.length ? 0 : -1;      // first match is ready for Enter
      renderList();
    });
    input.addEventListener('blur', function () { setTimeout(close, 120); });
    input.addEventListener('keydown', function (e) {
      if (e.key === 'ArrowDown') { move(1); e.preventDefault(); }
      else if (e.key === 'ArrowUp') { move(-1); e.preventDefault(); }
      else if (e.key === 'Enter') {
        if (!list.hidden && active >= 0 && shown[active]) { toggle(shown[active]); }
        e.preventDefault();  // never submit the form from the search box
      } else if (e.key === 'Escape') { close(); }
      else if (e.key === 'Backspace' && !input.value) {
        var picked = options.filter(function (o) { return o.selected; });
        if (picked.length) toggle(picked[picked.length - 1]);
      }
    });
    box.addEventListener('mousedown', function (e) { if (e.target === box || e.target === chips) { e.preventDefault(); input.focus(); } });
    renderChips();
  }
  function initMultiSelects() {
    document.querySelectorAll('select[multiple][data-rhr-multiselect]').forEach(initMultiSelect);
  }

  function init() {
    initTheme();
    initNav();
    initTabs();
    initTabReveal();
    initAutosubmit();
    initConditional();
    initMultiSelects();
    document.querySelectorAll('[data-rhr-picker]').forEach(initPicker);
  }

  if (document.readyState === 'loading') {
    document.addEventListener('DOMContentLoaded', init);
  } else {
    init();
  }
})();

/* Attendance clock: live elapsed time since clock-in or the start of a
   break (display only; the server records the time), and the collapsible
   floating clock (collapsed by default; the choice is remembered per browser). */
(function () {
  'use strict';
  var KEY = 'rhr-dock-collapsed';
  function pad(n) { return (n < 10 ? '0' : '') + n; }
  function store(get, value) {
    try {
      // Collapsed unless the user opened it (it should not cover the page).
      if (get) { return window.localStorage.getItem(KEY) !== '0'; }
      window.localStorage.setItem(KEY, value ? '1' : '0');
    } catch (e) { /* storage unavailable: not remembered */ }
    return true;
  }
  function tick() {
    var nodes = document.querySelectorAll('[data-rhr-clock-since]');
    for (var i = 0; i < nodes.length; i++) {
      var node = nodes[i];
      var since = parseInt(node.getAttribute('data-rhr-clock-since'), 10) * 1000;
      if (!since) { continue; }
      var out = node.hasAttribute('data-rhr-clock-plain') ? node : node.querySelector('.rhr-att-elapsed');
      if (!out) { continue; }
      var minutes = Math.max(0, Math.floor((Date.now() - since) / 60000));
      var text = Math.floor(minutes / 60) + ':' + pad(minutes % 60);
      out.textContent = node.hasAttribute('data-rhr-clock-plain') ? text : '(' + text + ')';
    }
  }
  function setCollapsed(dock, toggle, collapsed) {
    dock.classList.toggle('rhr-dock--collapsed', collapsed);
    toggle.setAttribute('aria-expanded', collapsed ? 'false' : 'true');
  }
  function init() {
    if (document.querySelector('[data-rhr-clock-since]')) {
      tick();
      window.setInterval(tick, 20000);
    }
    var dock = document.querySelector('[data-rhr-dock]');
    if (!dock) { return; }
    var toggle = dock.querySelector('[data-rhr-dock-toggle]');
    setCollapsed(dock, toggle, store(true));
    toggle.addEventListener('click', function () {
      var collapsed = !dock.classList.contains('rhr-dock--collapsed');
      setCollapsed(dock, toggle, collapsed);
      store(false, collapsed);
    });
    var app = dock.closest('.rhr-app');
    if (app) { app.classList.add('rhr-app--dock'); }
  }
  if (document.readyState === 'loading') { document.addEventListener('DOMContentLoaded', init); } else { init(); }
})();
