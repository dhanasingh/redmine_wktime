/* RedmineKit HR – dashboard engine (plain ES5, no dependencies).
   Lazy/refreshing widgets, paging, chart tooltips, drag-and-drop layout
   editing. Everything works without it: widgets render server-side and
   the edit controls are ordinary forms. */
(function () {
  'use strict';

  function qsa(root, sel) { return Array.prototype.slice.call(root.querySelectorAll(sel)); }

  function csrf() {
    var meta = document.querySelector('meta[name="csrf-token"]');
    return meta ? meta.getAttribute('content') : '';
  }

  function announce(dash, text) {
    var live = dash.querySelector('[data-rhr-dash-live]');
    if (live) { live.textContent = ''; window.setTimeout(function () { live.textContent = text; }, 50); }
  }

  function load(card, url) {
    var body = card.querySelector('[data-rhr-dash-body]');
    if (!body) return;
    body.setAttribute('aria-busy', 'true');
    var xhr = new XMLHttpRequest();
    xhr.open('GET', url || card.getAttribute('data-src'), true);
    xhr.setRequestHeader('X-Requested-With', 'XMLHttpRequest');
    xhr.onload = function () {
      body.setAttribute('aria-busy', 'false');
      if (xhr.status === 200) { body.innerHTML = xhr.responseText; }
    };
    xhr.onerror = function () { body.setAttribute('aria-busy', 'false'); };
    xhr.send();
  }

  function initCards(dash) {
    qsa(dash, '.rhr-dash-card').forEach(function (card) {
      var body = card.querySelector('[data-rhr-dash-body]');
      if (body && body.getAttribute('aria-busy') === 'true') load(card);
      var refresh = parseInt(card.getAttribute('data-refresh'), 10);
      if (refresh >= 60) {
        window.setInterval(function () { if (!document.hidden) load(card); }, refresh * 1000);
      }
      var btn = card.querySelector('[data-rhr-refresh]');
      if (btn) btn.addEventListener('click', function () { load(card); });
      card.addEventListener('click', function (e) {
        var link = e.target.closest ? e.target.closest('[data-rhr-dash-page]') : null;
        if (link) { e.preventDefault(); load(card, link.getAttribute('href')); }
      });
    });
  }

  function initTooltips(dash) {
    var tip = document.createElement('div');
    tip.className = 'rhr-dash-tip';
    tip.setAttribute('role', 'tooltip');
    tip.hidden = true;
    document.body.appendChild(tip);
    dash.addEventListener('mousemove', function (e) {
      var el = e.target.closest ? e.target.closest('[data-tip]') : null;
      if (!el) { tip.hidden = true; return; }
      tip.textContent = el.getAttribute('data-tip');
      tip.hidden = false;
      tip.style.left = (e.clientX + 12) + 'px';
      tip.style.top = (e.clientY + 12) + 'px';
    });
    dash.addEventListener('mouseleave', function () { tip.hidden = true; });
  }

  function initAutosubmit(dash) {
    qsa(dash, '[data-rhr-autosubmit]').forEach(function (sel) {
      sel.addEventListener('change', function () { if (sel.form) sel.form.submit(); });
    });
  }

  // Drag and drop: reorders the desktop layout and posts it as JSON.
  function initDrag(dash) {
    if (dash.getAttribute('data-edit') !== '1') return;
    var grid = dash.querySelector('[data-rhr-dash-grid]');
    if (!grid) return;
    var dragged = null;
    qsa(grid, '.rhr-dash-card').forEach(function (card) {
      card.setAttribute('draggable', 'true');
      card.addEventListener('dragstart', function (e) {
        dragged = card;
        card.classList.add('is-dragging');
        if (e.dataTransfer) { e.dataTransfer.effectAllowed = 'move'; e.dataTransfer.setData('text/plain', card.getAttribute('data-widget')); }
      });
      card.addEventListener('dragend', function () {
        card.classList.remove('is-dragging');
        qsa(grid, '.is-drop-target').forEach(function (c) { c.classList.remove('is-drop-target'); });
      });
      card.addEventListener('dragover', function (e) {
        if (!dragged || dragged === card) return;
        e.preventDefault();
        card.classList.add('is-drop-target');
      });
      card.addEventListener('dragleave', function () { card.classList.remove('is-drop-target'); });
      card.addEventListener('drop', function (e) {
        e.preventDefault();
        card.classList.remove('is-drop-target');
        if (!dragged || dragged === card) return;
        var cards = qsa(grid, '.rhr-dash-card').sort(function (a, b) {
          return parseInt(a.style.getPropertyValue('--od'), 10) - parseInt(b.style.getPropertyValue('--od'), 10);
        });
        var from = cards.indexOf(dragged);
        var to = cards.indexOf(card);
        cards.splice(from, 1);
        cards.splice(to, 0, dragged);
        cards.forEach(function (c, i) { c.style.setProperty('--od', i); c.style.setProperty('--ot', i); });
        save(dash, cards);
      });
    });
  }

  function save(dash, cards) {
    var desktop = cards.map(function (c) { return { w: c.getAttribute('data-widget'), s: parseInt(c.getAttribute('data-size'), 10) }; });
    var tablet = cards.map(function (c) { return { w: c.getAttribute('data-widget'), s: parseInt(c.getAttribute('data-tablet'), 10) }; });
    var layout = { desktop: desktop, tablet: tablet, mobile: [] };
    var xhr = new XMLHttpRequest();
    xhr.open('POST', dash.getAttribute('data-layout-url'), true);
    xhr.setRequestHeader('Content-Type', 'application/x-www-form-urlencoded');
    xhr.setRequestHeader('X-Requested-With', 'XMLHttpRequest');
    xhr.setRequestHeader('X-CSRF-Token', csrf());
    xhr.setRequestHeader('Accept', 'application/json');
    xhr.onload = function () {
      var text = '';
      try { text = JSON.parse(xhr.responseText).message || ''; } catch (err) { text = ''; }
      announce(dash, text);
    };
    xhr.send('layout=' + encodeURIComponent(JSON.stringify(layout)));
  }

  function initCustomRange(dash) {
    var range = dash.querySelector('#rhr-df-range');
    if (!range) return;
    function toggle() {
      qsa(dash, '.rhr-dash-custom').forEach(function (f) { f.style.display = range.value === 'custom' ? '' : 'none'; });
    }
    range.addEventListener('change', toggle);
    toggle();
  }

  function init() {
    qsa(document, '[data-rhr-dashboard]').forEach(function (dash) {
      initCards(dash);
      initTooltips(dash);
      initAutosubmit(dash);
      initDrag(dash);
      initCustomRange(dash);
    });
  }

  if (document.readyState === 'loading') { document.addEventListener('DOMContentLoaded', init); } else { init(); }
}());
