/* RedmineKit HR - holiday calendar enhancements (original work, no
 * libraries). Without JavaScript every link opens a normal page and the leave
 * form keeps its "Calculate days" button. */
(function () {
  'use strict';

  // --- holiday detail dialog ------------------------------------------------
  var lastTrigger = null;

  function dialogFor(link) {
    var app = link.closest('.rhr-app') || document;
    return app.querySelector('#rhr-hv-dialog');
  }

  function openDetail(link) {
    var dialog = dialogFor(link);
    if (!dialog || typeof dialog.showModal !== 'function' || !window.fetch) return false;
    var body = dialog.querySelector('[data-rhr-hv-dialog-body]');
    fetch(link.getAttribute('href'), { headers: { 'X-Requested-With': 'XMLHttpRequest', 'Accept': 'text/html' }, credentials: 'same-origin' })
      .then(function (response) {
        if (!response.ok) throw new Error('status ' + response.status);
        return response.text();
      })
      .then(function (html) {
        body.innerHTML = html;
        lastTrigger = link;
        dialog.showModal();
        var heading = dialog.querySelector('h2');
        if (heading) { heading.setAttribute('tabindex', '-1'); heading.focus(); }
      })
      .catch(function () { window.location.href = link.getAttribute('href'); });
    return true;
  }

  document.addEventListener('click', function (event) {
    var link = event.target.closest('a[data-rhr-holiday]');
    if (!link || event.metaKey || event.ctrlKey || event.shiftKey || event.button !== 0) return;
    if (openDetail(link)) event.preventDefault();
  });

  document.addEventListener('close', function (event) {
    if (event.target && event.target.id === 'rhr-hv-dialog' && lastTrigger) {
      lastTrigger.focus();
      lastTrigger = null;
    }
  }, true);

  // Click on the backdrop closes the dialog.
  document.addEventListener('click', function (event) {
    var dialog = event.target;
    if (dialog && dialog.id === 'rhr-hv-dialog' && dialog.open) {
      var r = dialog.getBoundingClientRect();
      if (event.clientX < r.left || event.clientX > r.right || event.clientY < r.top || event.clientY > r.bottom) dialog.close();
    }
  });

  // --- leave form: live day-by-day calculation ---------------------------------
  function initLeaveForm(form) {
    var target = document.getElementById('rhr-leave-preview');
    if (!target || !window.fetch || !window.DOMParser) return;
    var timer = null;
    var counter = 0;

    function ready() {
      var start = form.querySelector('[name="leave[start_on]"]');
      var end = form.querySelector('[name="leave[end_on]"]');
      var type = form.querySelector('[name="leave[leave_type_id]"]');
      return start && end && type && start.value && end.value && type.value && end.value >= start.value;
    }

    function refresh() {
      if (!ready()) return;
      var data = new FormData(form);
      data.set('preview', '1');
      var mine = ++counter;
      fetch(form.getAttribute('action'), { method: 'POST', body: data, credentials: 'same-origin', headers: { 'Accept': 'text/html' } })
        .then(function (response) { return response.text(); })
        .then(function (html) {
          if (mine !== counter) return;
          var doc = new DOMParser().parseFromString(html, 'text/html');
          var fresh = doc.getElementById('rhr-leave-preview');
          if (fresh) target.innerHTML = fresh.innerHTML;
        })
        .catch(function () { /* keep the button fallback */ });
    }

    form.addEventListener('change', function (event) {
      if (!event.target.name || event.target.name.indexOf('leave[') !== 0 || event.target.name === 'leave[reason]') return;
      window.clearTimeout(timer);
      timer = window.setTimeout(refresh, 250);
    });
    refresh();
  }

  function init() {
    var form = document.querySelector('form[data-rhr-leave-form]');
    if (form) initLeaveForm(form);
  }

  if (document.readyState === 'loading') document.addEventListener('DOMContentLoaded', init);
  else init();
}());
