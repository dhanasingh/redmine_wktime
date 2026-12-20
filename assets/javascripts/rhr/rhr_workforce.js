/* Project & Workforce Integration – shared behaviour, the allocation form
   (live validation, project members first) and the resource planning
   calendar (day / week / month / timeline, drag and drop, resize).
   Plain JavaScript, no libraries, no inline scripts: everything is wired
   through data attributes. The server validates every change again. */
(function () {
  'use strict';
  var RW = window.RhrWorkforce = window.RhrWorkforce || {};
  var DAY = 86400000;

  // ---------------------------------------------------------------- utils

  function csrf() {
    var m = document.querySelector('meta[name="csrf-token"]');
    return m ? m.getAttribute('content') : '';
  }

  function el(tag, attrs, children) {
    var node = document.createElement(tag);
    if (attrs) {
      Object.keys(attrs).forEach(function (k) {
        var v = attrs[k];
        if (v === null || v === undefined || v === false) return;
        if (k === 'text') node.textContent = v;
        else if (k === 'className') node.className = v;
        else if (k === 'style') node.setAttribute('style', v);
        else node.setAttribute(k, v === true ? '' : v);
      });
    }
    (children || []).forEach(function (c) {
      if (c === null || c === undefined || c === false) return;
      node.appendChild(typeof c === 'string' ? document.createTextNode(c) : c);
    });
    return node;
  }

  function fmt(template, values) {
    return String(template || '').replace(/%\{(\w+)\}/g, function (_, k) {
      return values && values[k] !== undefined ? values[k] : '';
    });
  }

  function dayNo(iso) {
    var p = iso.split('-');
    return Math.round(Date.UTC(+p[0], +p[1] - 1, +p[2]) / DAY);
  }

  function isoOf(n) {
    var d = new Date(n * DAY);
    var m = d.getUTCMonth() + 1;
    var day = d.getUTCDate();
    return d.getUTCFullYear() + '-' + (m < 10 ? '0' : '') + m + '-' + (day < 10 ? '0' : '') + day;
  }

  function num(v, digits) {
    if (v === null || v === undefined) return '–';
    return Number(v).toFixed(digits === undefined ? 1 : digits);
  }

  function freeClass(p) {
    if (p === null || p === undefined) return 'rwf-h-off';
    if (p >= 50) return 'rwf-h-1';
    if (p >= 20) return 'rwf-h-2';
    if (p > 0) return 'rwf-h-3';
    return 'rwf-h-4';
  }

  function parseJSON(text, fallback) {
    try { return JSON.parse(text || ''); } catch (e) { return fallback; }
  }

  // POST form-encoded data; resolves {status, ok, json}.
  RW.post = function (url, data) {
    var body = new URLSearchParams();
    Object.keys(data).forEach(function (k) {
      var v = data[k];
      if (v === null || v === undefined) return;
      if (Array.isArray(v)) v.forEach(function (x) { body.append(k, x); });
      else body.append(k, v);
    });
    return fetch(url, {
      method: 'POST', credentials: 'same-origin', body: body.toString(),
      headers: {'X-CSRF-Token': csrf(), 'Accept': 'application/json', 'X-Requested-With': 'XMLHttpRequest',
                'Content-Type': 'application/x-www-form-urlencoded;charset=UTF-8'}
    }).then(function (r) {
      return r.text().then(function (t) { return {status: r.status, ok: r.ok, json: parseJSON(t, {})}; });
    });
  };

  RW.getJSON = function (url) {
    return fetch(url, {credentials: 'same-origin', headers: {'Accept': 'application/json', 'X-Requested-With': 'XMLHttpRequest'}})
      .then(function (r) {
        return r.text().then(function (t) { return {status: r.status, ok: r.ok, json: parseJSON(t, {})}; });
      });
  };

  function errorMessage(res, fallback) {
    return (res && res.json && res.json.error && res.json.error.message) || fallback;
  }

  // ------------------------------------------------------ allocation form

  function initAllocationForm(form) {
    var labels = parseJSON(form.getAttribute('data-labels'), {});
    var project = form.querySelector('[data-rwf-project]');
    var employee = form.querySelector('[data-rwf-employee]');
    var out = form.querySelector('[data-rwf-check]');
    var timer = null;
    var seq = 0;
    var original = Array.prototype.slice.call(employee.querySelectorAll('option')).filter(function (o) { return o.value; })
      .map(function (o, i) { return {value: o.value, text: o.textContent, index: i}; });
    original.sort(function (a, b) { return a.text.localeCompare(b.text); });

    function toggleMode() {
      var checked = form.querySelector('[data-rwf-mode]:checked');
      var mode = checked ? checked.value : 'percent';
      Array.prototype.forEach.call(form.querySelectorAll('[data-rwf-mode-field]'), function (f) {
        f.hidden = f.getAttribute('data-rwf-mode-field') !== mode;
      });
    }

    // Members of the chosen project first.
    function regroup() {
      var opt = project.options[project.selectedIndex];
      var ids = opt && opt.getAttribute('data-members') ? opt.getAttribute('data-members').split(',') : [];
      var selected = employee.value;
      while (employee.firstChild) employee.removeChild(employee.firstChild);
      employee.appendChild(el('option', {value: ''}));
      function option(o) { return el('option', {value: o.value, selected: o.value === selected, text: o.text}); }
      if (ids.length) {
        var members = el('optgroup', {label: labels.members});
        var others = el('optgroup', {label: labels.others});
        original.forEach(function (o) { (ids.indexOf(o.value) >= 0 ? members : others).appendChild(option(o)); });
        employee.appendChild(members);
        if (others.children.length) employee.appendChild(others);
      } else {
        original.forEach(function (o) { employee.appendChild(option(o)); });
      }
    }

    function render(json) {
      while (out.firstChild) out.removeChild(out.firstChild);
      if (json.errors && json.errors.length) {
        out.appendChild(el('div', {className: 'rhr-alert rhr-alert--danger'}, [
          el('strong', {text: labels.errors}),
          el('ul', null, json.errors.map(function (m) { return el('li', {text: m}); }))]));
      }
      if (json.warnings && json.warnings.length) {
        var blocking = json.warnings.some(function (w) { return w.blocking; });
        out.appendChild(el('p', {className: 'rwf-pl-check-title', text: labels.warnings}));
        out.appendChild(el('ul', {className: 'rwf-warnings'}, json.warnings.map(function (w) {
          return el('li', {className: w.blocking ? '' : 'rwf-info', text: w.message});
        })));
        var s0 = json.capacity_summary;
        if (blocking) out.appendChild(el('p', {className: 'rhr-small', text: s0 && !s0.can_override ? labels.no_override : labels.blocking}));
      }
      var s = json.capacity_summary;
      if (s) {
        var items = [[labels.planned, json.planned_hours], [labels.capacity, s.capacity], [labels.leave, s.leave],
                     [labels.other, s.other_allocations], [labels.available, s.available], [labels.after, s.after]];
        out.appendChild(el('dl', {className: 'rwf-pl-summary'}, items.map(function (it, i) {
          return el('div', null, [el('dt', {text: it[0]}),
                                  el('dd', {className: i === 5 && it[1] < 0 ? 'rwf-pl-neg' : null, text: num(it[1]) + ' h'})]);
        })));
        if (!(json.warnings && json.warnings.length) && !(json.errors && json.errors.length)) {
          out.appendChild(el('p', {className: 'rhr-small rwf-pl-ok', text: labels.ok}));
        }
      }
    }

    function check() {
      if (!project.value || !employee.value) return;
      var data = {};
      var fd = new FormData(form);
      fd.forEach(function (v, k) {
        if (k === '_method' || k === 'confirm' || k === 'override_reason') return;
        if (data[k] === undefined) data[k] = v; else data[k] = [].concat(data[k], v);
      });
      if (form.getAttribute('data-allocation-id')) data.id = form.getAttribute('data-allocation-id');
      var mine = ++seq;
      out.setAttribute('aria-busy', 'true');
      RW.post(form.getAttribute('data-check-url'), data).then(function (res) {
        if (mine !== seq) return;
        out.removeAttribute('aria-busy');
        if (!res.ok) { render({errors: [errorMessage(res, labels.failed)]}); return; }
        render(res.json);
      }).catch(function () { out.removeAttribute('aria-busy'); render({errors: [labels.failed]}); });
    }

    function schedule() {
      clearTimeout(timer);
      timer = setTimeout(check, 450);
    }

    Array.prototype.forEach.call(form.querySelectorAll('[data-rwf-mode]'), function (r) {
      r.addEventListener('change', toggleMode);
    });
    project.addEventListener('change', regroup);
    form.addEventListener('change', schedule);
    form.addEventListener('input', function (e) {
      if (e.target && e.target.type !== 'textarea') schedule();
    });
    toggleMode();
    if (project.value) regroup();
    check();
  }

  // ------------------------------------------------- planning calendar

  function Planner(root) {
    this.root = root;
    this.view = root.getAttribute('data-view');
    this.url = root.getAttribute('data-url');
    this.pageUrl = root.getAttribute('data-page-url');
    this.labels = parseJSON(root.getAttribute('data-labels'), {});
    this.weekdays = parseJSON(root.getAttribute('data-weekdays'), []);
    this.status = root.querySelector('[data-rwf-status]');
    this.board = root.querySelector('[data-rwf-board]');
    this.dialog = document.querySelector('[data-rwf-dialog]');
    this.page = 1;
    this.person = null;
    this.overlay = false;
    var self = this;
    var box = root.querySelector('[data-rwf-issue-overlay]');
    if (box) {
      try { this.overlay = window.localStorage.getItem('rwf-issue-overlay') === '1'; } catch (e) { /* storage blocked */ }
      box.checked = this.overlay;
      box.addEventListener('change', function () {
        self.overlay = box.checked;
        try { window.localStorage.setItem('rwf-issue-overlay', box.checked ? '1' : '0'); } catch (e) { /* storage blocked */ }
        if (self.data) self.render();
      });
    }
    var m = /[?&]page=(\d+)/.exec(this.url);
    if (m) this.page = +m[1];
    this.load();
  }

  Planner.prototype.say = function (text, tone) {
    this.status.textContent = text || '';
    this.status.className = 'rwf-status-line' + (tone ? ' rwf-pl-say-' + tone : '');
  };

  Planner.prototype.dataUrl = function () {
    var url = this.url.replace(/([?&])page=\d+&?/, '$1').replace(/[?&]$/, '');
    return url + (url.indexOf('?') >= 0 ? '&' : '?') + 'page=' + this.page;
  };

  Planner.prototype.load = function (message) {
    var self = this;
    self.board.setAttribute('aria-busy', 'true');
    if (!message) self.say(self.labels.loading);
    return RW.getJSON(self.dataUrl()).then(function (res) {
      self.board.removeAttribute('aria-busy');
      if (!res.ok) { self.say(errorMessage(res, self.labels.failed), 'error'); return; }
      self.data = res.json;
      self.index();
      self.render();
      self.say(message || fmt(self.labels.loaded, {count: self.data.total}), message ? 'ok' : null);
    }).catch(function () {
      self.board.removeAttribute('aria-busy');
      self.say(self.labels.failed, 'error');
    });
  };

  Planner.prototype.index = function () {
    var d = this.data;
    this.from = dayNo(d.from);
    this.to = dayNo(d.to);
    this.n = this.to - this.from + 1;
    this.today = dayNo(d.today);
    this.byEmployee = {};
    var self = this;
    d.employees.forEach(function (e) { self.byEmployee[e.id] = e; });
    this.allocById = {};
    d.allocations.forEach(function (a) { self.allocById[a.id] = a; });
  };

  Planner.prototype.render = function () {
    var b = this.board;
    while (b.firstChild) b.removeChild(b.firstChild);
    if (!this.data.employees.length) {
      b.appendChild(el('div', {className: 'rhr-empty', role: 'status'}, [el('p', {text: this.labels.no_employees})]));
      return;
    }
    if (this.view === 'month') b.appendChild(this.month());
    else if (this.view === 'day') b.appendChild(this.dayList());
    else if (this.view === 'workload') b.appendChild(this.workload());
    else b.appendChild(this.gantt());
    if (this.data.pages > 1) b.appendChild(this.pager());
  };

  Planner.prototype.pager = function () {
    var self = this;
    var nav = el('nav', {className: 'rwf-pl-pager', 'aria-label': self.labels.page});
    var prev = el('button', {type: 'button', className: 'rhr-btn rhr-btn--sm', disabled: self.page <= 1, text: self.labels.prev_page});
    var next = el('button', {type: 'button', className: 'rhr-btn rhr-btn--sm', disabled: self.page >= self.data.pages, text: self.labels.next_page});
    prev.addEventListener('click', function () { self.page -= 1; self.load(); });
    next.addEventListener('click', function () { self.page += 1; self.load(); });
    nav.appendChild(prev);
    nav.appendChild(el('span', {className: 'rhr-small', text: self.page + ' / ' + self.data.pages}));
    nav.appendChild(next);
    return nav;
  };

  Planner.prototype.pos = function (fromIso, toIso) {
    var a = Math.max(dayNo(fromIso), this.from);
    var b = Math.min(dayNo(toIso), this.to);
    return 'left:' + ((a - this.from) * 100 / this.n).toFixed(4) + '%;width:' + ((b - a + 1) * 100 / this.n).toFixed(4) + '%';
  };

  Planner.prototype.amount = function (a) {
    return a.mode === 'percent' ? num(a.percent, 0) + ' %' : num(a.hours) + ' ' + this.labels.hours;
  };

  // Stacking: overlapping bars of one employee go to separate tracks.
  function tracks(list) {
    var ends = [];
    var result = {};
    list.slice().sort(function (x, y) {
      return x.start_on < y.start_on ? -1 : x.start_on > y.start_on ? 1 : x.id - y.id;
    }).forEach(function (a) {
      var i = 0;
      while (i < ends.length && ends[i] >= a.start_on) i++;
      ends[i] = a.end_on;
      result[a.id] = i;
    });
    return {map: result, count: ends.length};
  }

  // Timeline (also the week view): employee rows, bars by date.
  Planner.prototype.gantt = function () {
    var self = this;
    var L = self.labels;
    var d = self.data;
    var px = self.n <= 7 ? 110 : (self.n <= 31 ? 34 : 15);
    var laneStyle = 'min-width:' + (self.n * px) + 'px';
    var wrap = el('div', {className: 'rwf-pl-gantt rwf-pl-gantt--' + self.view, role: 'region', 'aria-label': L.employee, tabindex: '0'});

    // Header: day ticks (or week starts on long ranges).
    var head = el('div', {className: 'rwf-pl-g-lane', style: laneStyle});
    d.days.forEach(function (day, i) {
      var weekStart = day.wday === 1;
      if (self.n > 31 && !weekStart && i !== 0) return;
      var span = self.n > 31 ? Math.min(7, self.n - i) : 1;
      var wd = self.weekdays[(day.wday + 6) % 7] || '';
      var text = self.n <= 7 ? (wd + ' ' + day.label) : (self.n > 31 ? day.label : String(day.day));
      var css = 'rwf-pl-g-tick' + ((day.wday === 0 || day.wday === 6) && self.n <= 31 ? ' rwf-pl-g-wkend' : '') +
        (weekStart && self.n <= 31 ? ' rwf-pl-g-mon' : '') + (dayNo(day.date) === self.today ? ' rwf-pl-g-today' : '');
      head.appendChild(el('span', {className: css, style: 'left:' + (i * 100 / self.n) + '%;width:' + (span * 100 / self.n) + '%',
                                   title: wd + ' ' + day.label, text: text}));
    });
    wrap.appendChild(el('div', {className: 'rwf-pl-g-row rwf-pl-g-head'}, [el('div', {className: 'rwf-pl-g-name', text: L.employee}), head]));

    // Project milestones and conflicts of the range.
    if (d.milestones.length || d.conflicts.some(function (c) { return !c.employee_id; })) {
      var lane = el('div', {className: 'rwf-pl-g-lane rwf-pl-g-events', style: laneStyle});
      d.milestones.forEach(function (m) {
        lane.appendChild(el('a', {className: 'rwf-pl-ms', href: m.url, style: self.pos(m.date, m.date),
                                  title: m.project + ' · ' + m.name + ' · ' + m.date}, [el('span', {className: 'rwf-pl-ms-dot', 'aria-hidden': 'true'}), m.name]));
      });
      d.conflicts.filter(function (c) { return !c.employee_id; }).forEach(function (c) {
        lane.appendChild(el('a', {className: 'rwf-pl-conf rwf-pl-conf--' + c.severity, href: c.url, style: self.pos(c.start_on, c.end_on) + ';top:26px',
                                  title: c.label + ' · ' + c.severity_label, text: c.label + (c.project ? ' · ' + c.project : '')}));
      });
      wrap.appendChild(el('div', {className: 'rwf-pl-g-row'}, [el('div', {className: 'rwf-pl-g-name', text: L.milestones + ' / ' + L.conflicts}), lane]));
    }

    var byEmp = {};
    d.allocations.forEach(function (a) { (byEmp[a.employee_id] = byEmp[a.employee_id] || []).push(a); });
    var confByEmp = {};
    d.conflicts.forEach(function (c) { if (c.employee_id) (confByEmp[c.employee_id] = confByEmp[c.employee_id] || []).push(c); });

    d.employees.forEach(function (e) {
      var list = byEmp[e.id] || [];
      var t = tracks(list);
      var rows = Math.max(t.count, 1) + (e.leave.length ? 1 : 0) + ((confByEmp[e.id] || []).length ? 1 : 0);
      var lane = el('div', {className: 'rwf-pl-g-lane', style: laneStyle + ';height:' + (18 + rows * 26) + 'px', 'data-lane': '1'});
      // Background: days off / not employed / holidays, today.
      e.days.forEach(function (day, i) {
        var style = 'left:' + (i * 100 / self.n) + '%;width:' + (100 / self.n) + '%';
        if (day.holiday) lane.appendChild(el('span', {className: 'rwf-pl-g-hol', style: style, title: L.holiday + ': ' + day.holiday}));
        else if (day.cap <= 0.01) lane.appendChild(el('span', {className: 'rwf-pl-g-off', style: style, title: day.employed ? null : L.not_employed}));
      });
      if (self.today >= self.from && self.today <= self.to) {
        lane.appendChild(el('span', {className: 'rwf-pl-g-now', style: 'left:' + ((self.today - self.from) * 100 / self.n) + '%', 'aria-hidden': 'true'}));
      }
      list.forEach(function (a) { lane.appendChild(self.bar(a, t.map[a.id])); });
      var next = Math.max(t.count, 1);
      e.leave.forEach(function (p) {
        lane.appendChild(el('span', {className: 'rwf-bar rwf-bar--leave rwf-pl-bar', style: self.pos(p.start_on, p.end_on) + ';top:' + (6 + next * 26) + 'px',
                                     title: L.leave + ': ' + p.label + ' · ' + p.start_on + ' – ' + p.end_on, text: p.label}));
      });
      if (e.leave.length) next += 1;
      (confByEmp[e.id] || []).forEach(function (c) {
        lane.appendChild(el('a', {className: 'rwf-pl-conf rwf-pl-conf--' + c.severity, href: c.url, style: self.pos(c.start_on, c.end_on) + ';top:' + (6 + next * 26) + 'px',
                                  title: c.label + ' · ' + c.severity_label, text: c.label + (c.project ? ' · ' + c.project : '')}));
      });
      // Free capacity strip (per day).
      var strip = el('div', {className: 'rwf-pl-free', 'aria-hidden': 'true'});
      e.days.forEach(function (day, i) {
        if (day.free === null) return;
        strip.appendChild(el('span', {className: freeClass(day.free), style: 'left:' + (i * 100 / self.n) + '%;width:' + (100 / self.n) + '%',
                                      title: d.days[i].label + ' · ' + L.free + ' ' + day.free + ' %'}));
      });
      lane.appendChild(strip);
      var row = el('div', {className: 'rwf-pl-g-row', 'data-employee-id': e.id}, [self.nameCell(e), lane]);
      wrap.appendChild(row);
    });
    return wrap;
  };

  Planner.prototype.nameCell = function (e) {
    var L = this.labels;
    var name = e.url ? el('a', {href: e.url, text: e.name, title: L.profile}) : el('span', {text: e.name});
    var free = this.freeOf(e);
    var details = el('details', {className: 'rwf-pl-more'}, [
      el('summary', {text: L.details + (e.issue_count ? ' · ' + L.issues + ' ' + e.issue_count : '')}),
      el('p', {className: 'rhr-small'}, [el('a', {href: e.allocations_url, text: L.allocations})]),
      el('p', {className: 'rhr-small rwf-pl-sub', text: L.leave}),
      e.leave.length ? el('ul', {className: 'rhr-small'}, e.leave.map(function (p) {
        return el('li', {text: p.label + ' · ' + p.start_on + (p.end_on !== p.start_on ? ' – ' + p.end_on : '')});
      })) : el('p', {className: 'rhr-small rwf-muted', text: L.no_leave}),
      el('p', {className: 'rhr-small rwf-pl-sub', text: L.issues}),
      e.issues.length ? el('ul', {className: 'rhr-small'}, e.issues.map(function (i) {
        return el('li', null, [el('a', {href: i.url, text: '#' + i.id + ' ' + i.subject}),
                              i.due_date ? ' · ' + L.due + ' ' + i.due_date : '']);
      })) : el('p', {className: 'rhr-small rwf-muted', text: L.no_issues}),
      e.issues_url && e.issue_count ? el('p', {className: 'rhr-small'}, [el('a', {href: e.issues_url, text: L.all_issues})]) : null
    ]);
    return el('div', {className: 'rwf-pl-g-name'}, [
      name,
      el('span', {className: 'rhr-small rwf-muted'}, [e.department || '', free === null ? '' : (e.department ? ' · ' : '') + L.free + ' ' + free + ' %']),
      details]);
  };

  // Free share of the employee over the range (capacity after leave).
  Planner.prototype.freeOf = function (e) {
    var net = 0;
    var avail = 0;
    e.days.forEach(function (d) {
      var n = Math.max(d.cap - d.leave, 0);
      net += n;
      avail += d.cap - d.leave - d.alloc;
    });
    return net > 0.01 ? Math.max(Math.round(avail * 100 / net), 0) : null;
  };

  Planner.prototype.bar = function (a, track) {
    var L = this.labels;
    var text = a.project + ' · ' + this.amount(a);
    var label = text + ', ' + a.start_on + ' – ' + a.end_on + ', ' + a.status_label + (a.critical ? ', ' + L.critical : '') + '. ' +
      (a.editable ? L.edit_hint : L.view_hint);
    var bar = el('div', {className: 'rwf-bar rwf-pl-bar rwf-bar--' + a.status + (a.critical ? ' rwf-pl-bar--critical' : ''),
                         style: this.pos(a.start_on, a.end_on) + ';top:' + (6 + track * 26) + 'px', tabindex: '0', role: 'link',
                         'aria-label': label, title: text + ' · ' + a.start_on + ' – ' + a.end_on + ' · ' + num(a.planned) + ' ' + L.hours,
                         'data-allocation-id': a.id, 'data-editable': a.editable ? '1' : '0'}, [el('span', {text: text})]);
    if (a.editable) bar.appendChild(el('span', {className: 'rwf-bar-handle', 'aria-hidden': 'true', 'data-handle': '1'}));
    this.wire(bar, a);
    return bar;
  };

  Planner.prototype.wire = function (bar, a) {
    var self = this;
    bar.addEventListener('keydown', function (ev) {
      if (ev.key === 'Enter' || ev.key === ' ') {
        ev.preventDefault();
        window.location.href = a.editable ? a.edit_url : a.url;
      }
    });
    bar.addEventListener('pointerdown', function (ev) {
      if (ev.button !== 0) return;
      var lane = bar.parentNode;
      var drag = {mode: ev.target.getAttribute('data-handle') ? 'resize' : 'move', x0: ev.clientX, y0: ev.clientY, days: 0,
                  dayW: lane.getBoundingClientRect().width / self.n, moved: false, width: bar.getBoundingClientRect().width,
                  target: null};
      if (!a.editable) drag.mode = 'click';
      try { bar.setPointerCapture(ev.pointerId); } catch (e) { /* old browsers */ }
      ev.preventDefault();

      function move(e2) {
        var dx = e2.clientX - drag.x0;
        var dy = e2.clientY - drag.y0;
        if (!drag.moved && Math.abs(dx) < 4 && Math.abs(dy) < 4) return;
        drag.moved = true;
        if (drag.mode === 'click') return;
        bar.classList.add('rwf-dragging');
        drag.days = Math.round(dx / drag.dayW);
        if (drag.mode === 'resize') {
          bar.style.width = Math.max(drag.width + drag.days * drag.dayW, drag.dayW * 0.6) + 'px';
        } else {
          bar.style.transform = 'translate(' + (drag.days * drag.dayW) + 'px,' + dy + 'px)';
          bar.style.pointerEvents = 'none';
          var under = document.elementFromPoint(e2.clientX, e2.clientY);
          bar.style.pointerEvents = '';
          var row = under && under.closest ? under.closest('[data-employee-id]') : null;
          if (drag.target && drag.target !== row) drag.target.classList.remove('rwf-pl-drop');
          drag.target = row;
          if (row) row.classList.add('rwf-pl-drop');
        }
      }

      function up() {
        bar.removeEventListener('pointermove', move);
        bar.removeEventListener('pointerup', up);
        bar.removeEventListener('pointercancel', cancel);
        if (drag.target) drag.target.classList.remove('rwf-pl-drop');
        bar.classList.remove('rwf-dragging');
        if (!drag.moved) { window.location.href = a.url; return; }
        if (drag.mode === 'click') return;
        var params = {start_on: a.start_on, end_on: a.end_on, employee_id: a.employee_id, lock_version: a.lock_version};
        if (drag.mode === 'resize') {
          var end = dayNo(a.end_on) + drag.days;
          params.end_on = isoOf(Math.max(end, dayNo(a.start_on)));
        } else {
          params.start_on = isoOf(dayNo(a.start_on) + drag.days);
          params.end_on = isoOf(dayNo(a.end_on) + drag.days);
          if (drag.target) params.employee_id = +drag.target.getAttribute('data-employee-id');
        }
        if (params.start_on === a.start_on && params.end_on === a.end_on && params.employee_id === a.employee_id) {
          self.render();
          return;
        }
        self.commit(a, params);
      }

      function cancel() {
        bar.removeEventListener('pointermove', move);
        bar.removeEventListener('pointerup', up);
        bar.removeEventListener('pointercancel', cancel);
        self.render();
      }

      bar.addEventListener('pointermove', move);
      bar.addEventListener('pointerup', up);
      bar.addEventListener('pointercancel', cancel);
    });
  };

  // Sends a move / resize; warnings open the confirmation dialog.
  Planner.prototype.commit = function (a, params) {
    var self = this;
    self.say(self.labels.saving);
    RW.post(a.move_url, params).then(function (res) {
      if (res.ok && res.json.saved) {
        self.load(self.labels.saved);
      } else if (res.ok && res.json.saved === false) {
        self.confirm(res.json, function (reason) {
          var again = {};
          Object.keys(params).forEach(function (k) { again[k] = params[k]; });
          again.confirm = '1';
          if (reason) again.override_reason = reason;
          self.commit(a, again);
        }, function () {
          self.render();
          self.say(self.labels.reverted);
        });
      } else {
        self.render();
        self.say(errorMessage(res, self.labels.failed), 'error');
        if (res.status === 409) self.load(errorMessage(res, self.labels.failed));
      }
    }).catch(function () {
      self.render();
      self.say(self.labels.failed, 'error');
    });
  };

  Planner.prototype.confirm = function (json, ok, cancel) {
    var dlg = this.dialog;
    var warnings = json.warnings || [];
    var blocking = !!json.blocking;
    var canOverride = !!json.can_override;
    if (!dlg || typeof dlg.showModal !== 'function') {
      var text = warnings.map(function (w) { return '• ' + w.message; }).join('\n');
      if (blocking && !canOverride) { window.alert(text); cancel(); return; }
      if (!window.confirm(text)) { cancel(); return; }
      if (blocking) {
        var r = window.prompt(this.labels.reason || '');
        if (!r) { cancel(); return; }
        ok(r);
      } else ok(null);
      return;
    }
    var list = dlg.querySelector('[data-rwf-dialog-list]');
    while (list.firstChild) list.removeChild(list.firstChild);
    warnings.forEach(function (w) { list.appendChild(el('li', {className: w.blocking ? '' : 'rwf-info', text: w.message})); });
    var reasonBox = dlg.querySelector('[data-rwf-dialog-reason]');
    var reason = reasonBox.querySelector('textarea');
    var blocked = dlg.querySelector('[data-rwf-dialog-blocked]');
    var err = dlg.querySelector('[data-rwf-dialog-error]');
    var okBtn = dlg.querySelector('[data-rwf-dialog-ok]');
    var cancelBtn = dlg.querySelector('[data-rwf-dialog-cancel]');
    reason.value = '';
    reasonBox.hidden = !(blocking && canOverride);
    blocked.hidden = !(blocking && !canOverride);
    okBtn.hidden = blocking && !canOverride;
    err.hidden = true;
    var done = false;
    function close(result) {
      if (done) return;
      done = true;
      okBtn.removeEventListener('click', onOk);
      cancelBtn.removeEventListener('click', onCancel);
      dlg.removeEventListener('cancel', onCancel);
      if (dlg.open) dlg.close();
      if (result === false) cancel(); else ok(result);
    }
    function onOk() {
      if (blocking && !reason.value.trim()) {
        err.textContent = reasonBox.querySelector('label').textContent;
        err.hidden = false;
        reason.focus();
        return;
      }
      close(blocking ? reason.value.trim() : null);
    }
    function onCancel(ev) { if (ev) ev.preventDefault(); close(false); }
    okBtn.addEventListener('click', onOk);
    cancelBtn.addEventListener('click', onCancel);
    dlg.addEventListener('cancel', onCancel);
    dlg.showModal();
    (blocking && canOverride ? reason : (okBtn.hidden ? cancelBtn : okBtn)).focus();
  };

  // Day view: one row per employee for the date.
  Planner.prototype.dayList = function () {
    var self = this;
    var L = self.labels;
    var d = self.data;
    var date = d.from;
    var table = el('table', {className: 'rhr-table rwf-pl-tbl rwf-pl-daytable'});
    table.appendChild(el('caption', {className: 'rhr-visually-hidden', text: d.days[0].label}));
    table.appendChild(el('thead', null, [el('tr', null, [L.employee, L.free, L.capacity, L.allocated, L.allocations, L.leave, L.issues]
      .map(function (t) { return el('th', {scope: 'col', text: t}); }))]));
    var body = el('tbody');
    d.employees.forEach(function (e) {
      var day = e.days[0];
      var allocs = d.allocations.filter(function (a) { return a.employee_id === e.id && a.start_on <= date && a.end_on >= date; });
      var leave = e.leave.filter(function (p) { return p.start_on <= date && p.end_on >= date; });
      var issues = e.issues.filter(function (i) { return (!i.start_date || i.start_date <= date) && (!i.due_date || i.due_date >= date); });
      var cell = el('td');
      allocs.forEach(function (a) {
        var chip = el('div', {className: 'rwf-pl-chip rwf-bar--' + a.status, tabindex: '0', role: 'link', 'aria-label': a.project + ' · ' + self.amount(a),
                              'data-allocation-id': a.id}, [a.project + ' · ' + self.amount(a)]);
        chip.addEventListener('click', function () { window.location.href = a.url; });
        chip.addEventListener('keydown', function (ev) {
          if (ev.key === 'Enter') window.location.href = a.editable ? a.edit_url : a.url;
        });
        cell.appendChild(chip);
      });
      if (!allocs.length) cell.appendChild(el('span', {className: 'rwf-muted', text: '–'}));
      var leaveCell = el('td', null, [day.holiday ? el('div', {className: 'rwf-pl-chip rwf-pl-chip--holiday', text: L.holiday + ': ' + day.holiday}) : null]
        .concat(leave.map(function (p) { return el('div', {className: 'rwf-pl-chip rwf-pl-chip--leave', text: p.label}); })));
      var issueCell = el('td', null, issues.length ? [el('ul', {className: 'rhr-small rwf-pl-ul'}, issues.map(function (i) {
        return el('li', null, [el('a', {href: i.url, text: '#' + i.id + ' ' + i.subject})]);
      }))] : [el('span', {className: 'rwf-muted', text: '–'})]);
      body.appendChild(el('tr', {'data-employee-id': e.id}, [
        el('th', {scope: 'row'}, [e.url ? el('a', {href: e.url, text: e.name}) : e.name, el('br'), el('span', {className: 'rhr-small rwf-muted', text: e.department || ''})]),
        el('td', null, [el('span', {className: 'rwf-pl-free-pill ' + freeClass(day.free), text: day.free === null ? '–' : day.free + ' %'}),
                        day.over ? el('span', {className: 'rhr-pill rhr-pill--danger', text: L.over}) : null]),
        el('td', {className: 'rwf-num', text: num(day.cap)}),
        el('td', {className: 'rwf-num', text: num(day.alloc)}),
        cell, leaveCell, issueCell]));
    });
    table.appendChild(body);
    var extras = el('div', {className: 'rwf-pl-dayextra'});
    if (d.milestones.length) {
      extras.appendChild(el('p', {className: 'rhr-small'}, [el('strong', {text: L.milestones + ': '})].concat(d.milestones.map(function (m, i) {
        return el('span', null, [i ? ', ' : '', el('a', {href: m.url, text: m.project + ' · ' + m.name})]);
      }))));
    }
    if (d.conflicts.length) {
      extras.appendChild(el('p', {className: 'rhr-small'}, [el('strong', {text: L.conflicts + ': '})].concat(d.conflicts.map(function (c, i) {
        return el('span', null, [i ? ', ' : '', el('a', {href: c.url, text: c.label + (c.project ? ' · ' + c.project : '')})]);
      }))));
    }
    return el('div', null, [extras, el('div', {className: 'rhr-table-wrap'}, [table])]);
  };


  // ------------------------------------------------- workload view

  function loadClass(alloc, net) {
    var r = alloc / net;
    if (r > 1.0001) return 'rwf-ld-over';
    if (r >= 0.85) return 'rwf-ld-high';
    if (r >= 0.5) return 'rwf-ld-mid';
    return 'rwf-ld-low';
  }

  // Columns: one per day (up to 31 days) or per week (Monday based).
  Planner.prototype.columns = function () {
    var d = this.data;
    var cols = [];
    if (d.days.length <= 31) {
      d.days.forEach(function (day, i) {
        cols.push({from: i, to: i, key: day.date, start: day.date, end: day.date, label: day.label, day: day});
      });
    } else {
      for (var i = 0; i < d.days.length; i += 7) {
        var j = Math.min(i + 6, d.days.length - 1);
        cols.push({from: i, to: j, key: d.days[i].date, start: d.days[i].date, end: d.days[j].date,
                   label: fmt(this.labels.week_of, {date: d.days[i].label}), short: d.days[i].label});
      }
    }
    return cols;
  };

  // Totals of one employee over a column.
  function sumDays(e, col) {
    var t = {cap: 0, leave: 0, alloc: 0, issue: 0, employed: false, holiday: [], working: false};
    for (var i = col.from; i <= col.to; i++) {
      var x = e.days[i];
      t.cap += x.cap; t.leave += x.leave; t.alloc += x.alloc; t.issue += x.issue || 0;
      if (x.employed) t.employed = true;
      if (x.cap > 0.01) t.working = true;
      if (x.holiday && t.holiday.indexOf(x.holiday) < 0) t.holiday.push(x.holiday);
    }
    t.net = Math.max(t.cap - t.leave, 0);
    return t;
  }

  Planner.prototype.workload = function () {
    var self = this;
    var L = self.labels;
    var d = self.data;
    var cols = self.columns();
    var daily = d.days.length <= 31;
    var table = el('table', {className: 'rwf-wl' + (daily ? ' rwf-wl--days' : ' rwf-wl--weeks')});
    table.appendChild(el('caption', {className: 'rhr-visually-hidden', text: L.load + ' · ' + d.from + ' – ' + d.to}));
    var head = el('tr', null, [el('th', {scope: 'col', className: 'rwf-wl-name', text: L.employee})]);
    cols.forEach(function (c) {
      var off = daily && (c.day.wday === 0 || c.day.wday === 6);
      var isToday = dayNo(c.start) <= self.today && dayNo(c.end) >= self.today;
      head.appendChild(el('th', {scope: 'col', className: (off ? 'rwf-wl-we' : '') + (isToday ? ' rwf-wl-today' : ''), title: c.label},
        daily ? [el('span', {className: 'rwf-wl-wd', text: self.weekdays[(c.day.wday + 6) % 7]}), el('span', {text: String(c.day.day)})]
              : [el('span', {className: 'rwf-wl-wd', text: self.weekdays[0]}), el('span', {text: c.short})]));
    });
    head.appendChild(el('th', {scope: 'col', className: 'rwf-wl-sum', text: L.load}));
    table.appendChild(el('thead', null, [head]));
    var body = el('tbody');
    var totals = cols.map(function () { return {net: 0, alloc: 0, issue: 0}; });
    d.employees.forEach(function (e) {
      var row = el('tr', {'data-employee-id': e.id});
      var all = {net: 0, alloc: 0};
      var cells = cols.map(function (c, ci) {
        var t = sumDays(e, c);
        all.net += t.net; all.alloc += t.alloc;
        totals[ci].net += t.net; totals[ci].alloc += t.alloc; totals[ci].issue += t.issue;
        return self.wlCell(e, c, t, daily);
      });
      var pct = all.net > 0.01 ? Math.round(all.alloc * 100 / all.net) : null;
      row.appendChild(el('th', {scope: 'row', className: 'rwf-wl-name'}, [
        e.url ? el('a', {href: e.url, text: e.name}) : el('span', {text: e.name}),
        el('span', {className: 'rhr-small rwf-muted', text: e.department || ''})]));
      cells.forEach(function (c) { row.appendChild(c); });
      row.appendChild(el('td', {className: 'rwf-wl-sum'}, [
        el('strong', {className: pct === null ? '' : loadClass(all.alloc, all.net) + '-text', text: pct === null ? '–' : pct + ' %'}),
        el('span', {className: 'rhr-small rwf-muted', text: num(all.alloc, 0) + ' / ' + num(all.net, 0) + ' ' + L.hours})]));
      body.appendChild(row);
    });
    table.appendChild(body);
    var foot = el('tr', null, [el('th', {scope: 'row', className: 'rwf-wl-name', text: L.team_total})]);
    var grand = {net: 0, alloc: 0};
    totals.forEach(function (t) {
      grand.net += t.net; grand.alloc += t.alloc;
      var p = t.net > 0.01 ? Math.round(t.alloc * 100 / t.net) : null;
      foot.appendChild(el('td', {className: p === null ? 'rwf-wl-off' : loadClass(t.alloc, t.net)},
        p === null ? [] : [el('span', {className: 'rwf-wl-pct', text: p + ' %'})].concat(self.overlay && t.issue > 0.05 ?
          [el('span', {className: 'rwf-wl-issue', text: '▲ ' + num(t.issue)})] : [])));
    });
    var gp = grand.net > 0.01 ? Math.round(grand.alloc * 100 / grand.net) : null;
    foot.appendChild(el('td', {className: 'rwf-wl-sum'}, [el('strong', {text: gp === null ? '–' : gp + ' %'}),
      el('span', {className: 'rhr-small rwf-muted', text: num(grand.alloc, 0) + ' / ' + num(grand.net, 0) + ' ' + L.hours})]));
    table.appendChild(el('tfoot', null, [foot]));
    self.panel = el('section', {className: 'rhr-card rwf-wl-panel', hidden: true, 'aria-live': 'polite', tabindex: '-1'});
    return el('div', null, [el('div', {className: 'rwf-wl-wrap'}, [table]), self.panel]);
  };

  Planner.prototype.wlCell = function (e, c, t, daily) {
    var self = this;
    var L = self.labels;
    var cls;
    var main;
    var label = e.name + ' · ' + c.label + ': ';
    if (!t.employed) {
      cls = 'rwf-wl-na'; main = ''; label += L.not_employed;
    } else if (t.net <= 0.01) {
      if (t.leave > 0.01) { cls = 'rwf-wl-leave'; main = L.leave; }
      else if (t.holiday.length) { cls = 'rwf-wl-holiday'; main = daily ? '★' : L.holiday; }
      else { cls = 'rwf-wl-off'; main = ''; }
      label += main || L.off;
      if (t.alloc > 0.01) cls += ' rwf-wl-clash';
    } else {
      cls = loadClass(t.alloc, t.net);
      main = num(t.alloc, daily ? 1 : 0) + '/' + num(t.net, 0);
      label += fmt(L.cell, {alloc: num(t.alloc), net: num(t.net)});
      if (t.leave > 0.01) { cls += ' rwf-wl-partleave'; label += ' · ' + L.leave + ' ' + num(t.leave) + ' ' + L.hours; }
      if (t.holiday.length) label += ' · ' + L.holiday + ': ' + t.holiday.join(', ');
    }
    if (dayNo(c.start) <= self.today && dayNo(c.end) >= self.today) cls += ' rwf-wl-today';
    var kids = [el('span', {className: 'rwf-wl-main', text: main})];
    if (self.overlay && t.issue > 0.05) {
      kids.push(el('span', {className: 'rwf-wl-issue', text: '▲ ' + num(t.issue)}));
      label += ' · ' + L.issue_hours + ': ' + num(t.issue);
    }
    var btn = el('button', {type: 'button', className: 'rwf-wl-cell', 'aria-label': label, title: label}, kids);
    btn.addEventListener('click', function () { self.wlDetails(e, c, t, btn); });
    return el('td', {className: cls}, [btn]);
  };

  // Details of one cell: figures, allocations, leave, holidays, issues.
  Planner.prototype.wlDetails = function (e, c, t, origin) {
    var self = this;
    var L = self.labels;
    var d = self.data;
    var p = self.panel;
    while (p.firstChild) p.removeChild(p.firstChild);
    var inRange = function (a, b) { return a <= c.end && b >= c.start; };
    var allocs = d.allocations.filter(function (a) { return a.employee_id === e.id && inRange(a.start_on, a.end_on); });
    var leave = e.leave.filter(function (x) { return inRange(x.start_on, x.end_on); });
    var issues = e.issues.filter(function (i) { return inRange(i.start_date || i.due_date, i.due_date || i.start_date); });
    var close = el('button', {type: 'button', className: 'rhr-btn rhr-btn--sm rhr-btn--ghost', text: L.close});
    close.addEventListener('click', function () { p.hidden = true; if (origin) origin.focus(); });
    p.appendChild(el('div', {className: 'rwf-wl-panel-head'}, [el('h2', {text: e.name + ' · ' + c.label}), close]));
    var free = t.net - t.alloc;
    p.appendChild(el('dl', {className: 'rwf-pl-summary'}, [
      [L.capacity, num(t.cap)], [L.leave + ' (' + L.hours + ')', num(t.leave)], [L.allocated, num(t.alloc)], [L.free + ' (' + L.hours + ')', num(free)], [L.issue_hours, num(t.issue)]
    ].map(function (it) { return el('div', null, [el('dt', {text: it[0]}), el('dd', {className: free < -0.01 && it[1] === num(free) ? 'rwf-ld-over-text' : '', text: it[1]})]); })));
    var lists = el('div', {className: 'rwf-wl-panel-cols'});
    lists.appendChild(el('div', null, [el('h3', {text: L.allocations}), allocs.length ? el('ul', {className: 'rwf-pl-ul rwf-wl-alloc'}, allocs.map(function (a) {
      return el('li', null, [el('a', {className: 'rwf-pl-chip rwf-bar--' + a.status, href: a.editable ? a.edit_url : a.url,
        text: a.project + ' · ' + self.amount(a) + (a.role ? ' · ' + a.role : '')}),
        el('span', {className: 'rhr-small rwf-muted', text: a.start_on + ' – ' + a.end_on + (a.critical ? ' · ' + L.critical : '')})]);
    })) : el('p', {className: 'rwf-muted', text: '–'})]));
    var away = leave.map(function (x) { return el('li', {className: 'rwf-pl-chip rwf-pl-chip--leave', text: x.label + ' · ' + x.start_on + ' – ' + x.end_on}); })
      .concat(t.holiday.map(function (h) { return el('li', {className: 'rwf-pl-chip rwf-pl-chip--holiday', text: L.holiday + ': ' + h}); }));
    lists.appendChild(el('div', null, [el('h3', {text: L.leave}), away.length ? el('ul', {className: 'rwf-pl-ul'}, away) : el('p', {className: 'rwf-muted', text: L.no_leave})]));
    lists.appendChild(el('div', null, [el('h3', {text: L.issues}), issues.length ? el('ul', {className: 'rhr-small rwf-pl-ul'}, issues.map(function (i) {
      return el('li', null, [el('a', {href: i.url, text: '#' + i.id + ' ' + i.subject}),
        el('span', {className: 'rwf-muted', text: ' · ' + i.project + (i.due_date ? ' · ' + L.due + ' ' + i.due_date : '') +
          (i.remaining ? ' · ' + L.remaining + ' ' + num(i.remaining) + ' ' + L.hours : '')})]);
    })) : el('p', {className: 'rwf-muted', text: L.no_issues}), e.issues_url ? el('a', {className: 'rhr-small', href: e.issues_url, text: L.all_issues}) : null]));
    p.appendChild(lists);
    var actions = el('p', {className: 'rwf-wl-actions'});
    if (c.from === c.to) {
      actions.appendChild(el('a', {className: 'rhr-btn rhr-btn--sm', href: self.pageUrl.replace(/([?&])view=\w+/, '$1view=day').replace(/([?&])date=[\d-]+/, '$1date=' + c.start), text: L.day}));
    }
    actions.appendChild(el('a', {className: 'rhr-btn rhr-btn--sm', href: e.allocations_url, text: L.allocations}));
    if (d.can_create && d.new_url) {
      actions.appendChild(el('a', {className: 'rhr-btn rhr-btn--sm rhr-btn--primary', text: fmt(L.new_for, {name: e.name}),
        href: d.new_url + '?employee_id=' + e.id + '&start_on=' + c.start + '&end_on=' + c.end}));
    }
    p.appendChild(actions);
    p.hidden = false;
    p.focus();
    if (p.scrollIntoView) p.scrollIntoView({block: 'nearest', behavior: 'smooth'});
  };

  // Month view: calendar grid. "Whole team": free share and booked hours
  // per day with holidays, milestones, conflicts and leave; one person:
  // that person's allocations as bars across the days they cover, leave,
  // holidays and issues due.
  Planner.prototype.month = function () {
    var self = this;
    var L = self.labels;
    var d = self.data;
    if (d.employees.length === 1) self.person = d.employees[0].id;
    else if (self.person && !self.byEmployee[self.person]) self.person = null;
    var person = self.person ? self.byEmployee[self.person] : null;
    var mid = d.days[Math.floor(d.days.length / 2)].date.slice(0, 7);
    var pick = el('select', {id: 'rwf-pl-person'}, [el('option', {value: '', text: L.whole_team})].concat(d.employees.map(function (e) {
      return el('option', {value: String(e.id), selected: person && person.id === e.id, text: e.name});
    })));
    pick.addEventListener('change', function () { self.person = pick.value ? +pick.value : null; self.render(); });
    var bar = el('p', {className: 'rwf-pl-options'}, [el('label', {'for': 'rwf-pl-person', text: L.person + ' '}), pick]);
    var table = el('table', {className: 'rwf-cal rwf-pl-month' + (person ? ' rwf-pl-month--person' : '')});
    table.appendChild(el('thead', null, [el('tr', null, self.weekdays.map(function (w) { return el('th', {scope: 'col', text: w}); }))]));
    var body = el('tbody');
    for (var w = 0; w < d.days.length; w += 7) {
      var tr = el('tr');
      for (var i = w; i < Math.min(w + 7, d.days.length); i++) tr.appendChild(self.monthCell(d.days[i], i, mid, person));
      body.appendChild(tr);
      if (person) body.appendChild(self.monthBars(person, w));
    }
    table.appendChild(body);
    return el('div', null, [bar, el('div', {className: 'rwf-pl-month-wrap'}, [table])]);
  };

  Planner.prototype.monthCell = function (day, i, mid, person) {
    var self = this;
    var L = self.labels;
    var d = self.data;
    var people = person ? [person] : d.employees;
    var net = 0;
    var alloc = 0;
    var leave = [];
    var holidays = {};
    people.forEach(function (e) {
      var x = e.days[i];
      net += Math.max(x.cap - x.leave, 0);
      alloc += x.alloc;
      if (x.holiday) holidays[x.holiday] = true;
      e.leave.forEach(function (p) { if (p.start_on <= day.date && p.end_on >= day.date) leave.push(person ? p.label : e.name + ' (' + p.label + ')'); });
    });
    var free = net > 0.01 ? Math.max(Math.round((net - alloc) * 100 / net), 0) : null;
    var items = [];
    Object.keys(holidays).forEach(function (h) { items.push(el('li', {className: 'rwf-pl-chip--holiday', title: h, text: h})); });
    d.milestones.filter(function (m) { return m.date === day.date; }).forEach(function (m) {
      items.push(el('li', {className: 'rwf-pl-chip--ms', title: m.project + ' · ' + m.name}, [el('a', {href: m.url, text: '◆ ' + m.project + ' · ' + m.name})]));
    });
    d.conflicts.filter(function (c) {
      return (!person || c.employee_id === person.id) && (c.start_on === day.date || (i === 0 && c.start_on < day.date && c.end_on >= day.date));
    }).forEach(function (c) {
      items.push(el('li', {className: 'rwf-pl-chip--conf', title: c.label + (c.project ? ' · ' + c.project : '')}, [el('a', {href: c.url, text: '⚠ ' + c.label})]));
    });
    if (leave.length) {
      items.push(el('li', {className: 'rwf-pl-chip--leave', title: leave.join(', '),
                           text: person ? leave.join(', ') : fmt(L.people_on_leave, {count: leave.length})}));
    }
    if (person) {
      person.issues.filter(function (x) { return x.due_date === day.date; }).forEach(function (x) {
        items.push(el('li', {className: 'rwf-pl-chip--issue', title: '#' + x.id + ' ' + x.subject + ' · ' + x.project},
          [el('a', {href: x.url, text: L.due + ' #' + x.id + ' ' + x.subject})]));
      });
    }
    var dayLink = el('a', {className: 'rwf-cal-day', href: self.pageUrl.replace(/([?&])view=\w+/, '$1view=day').replace(/([?&])date=[\d-]+/, '$1date=' + day.date),
                           'aria-label': day.label + ' · ' + L.day_view, text: String(day.day)});
    var cls = (day.date.slice(0, 7) !== mid ? 'rwf-other' : '') + (dayNo(day.date) === self.today ? ' rwf-pl-today' : '');
    var load = net > 0.01 ? el('div', {className: 'rwf-pl-load', title: fmt(L.cell, {alloc: num(alloc), net: num(net)})}, [
      el('span', {className: 'rwf-pl-load-bar ' + loadClass(alloc, net)}, [el('span', {style: 'width:' + Math.min(alloc * 100 / net, 100).toFixed(1) + '%'})]),
      el('span', {className: 'rwf-pl-load-txt', text: num(alloc, 0) + '/' + num(net, 0) + ' ' + L.hours})]) : null;
    var newUrl = d.can_create && d.new_url ? d.new_url + '?start_on=' + day.date + (person ? '&employee_id=' + person.id : '') : null;
    return el('td', {className: cls.trim() || null}, [
      el('div', {className: 'rwf-pl-cal-head'}, [dayLink, free === null ? null :
        el('span', {className: 'rwf-pl-free-pill ' + freeClass(free), title: L.free, text: free + ' %'})]),
      load,
      items.length ? el('ul', null, items) : null,
      newUrl ? el('a', {className: 'rwf-pl-add', href: newUrl, title: L.new_here, 'aria-label': L.new_here + ' · ' + day.label, text: '+'}) : null]);
  };

  // One week row of a person's allocations as bars spanning their days.
  Planner.prototype.monthBars = function (person, w) {
    var self = this;
    var d = self.data;
    var start = dayNo(d.days[w].date);
    var end = start + 6;
    var list = d.allocations.filter(function (a) { return a.employee_id === person.id && dayNo(a.start_on) <= end && dayNo(a.end_on) >= start; });
    var t = tracks(list);
    var lane = el('div', {className: 'rwf-pl-mbars', style: 'height:' + (Math.max(t.count, 1) * 24 + 4) + 'px'});
    list.forEach(function (a) {
      var s = Math.max(dayNo(a.start_on), start);
      var e = Math.min(dayNo(a.end_on), end);
      var text = a.project + ' · ' + self.amount(a);
      var bar = el('a', {className: 'rwf-bar rwf-pl-mbar rwf-bar--' + a.status + (a.critical ? ' rwf-pl-bar--critical' : '') +
                                     (dayNo(a.start_on) < start ? ' rwf-pl-mbar--cont' : '') + (dayNo(a.end_on) > end ? ' rwf-pl-mbar--more' : ''),
                         href: a.editable ? a.edit_url : a.url, title: text + ' · ' + a.start_on + ' – ' + a.end_on + ' · ' + a.status_label,
                         style: 'left:' + ((s - start) * 100 / 7).toFixed(3) + '%;width:' + ((e - s + 1) * 100 / 7).toFixed(3) + '%;top:' + (2 + t.map[a.id] * 24) + 'px'},
                     [el('span', {text: text})]);
      lane.appendChild(bar);
    });
    if (!list.length) lane.appendChild(el('span', {className: 'rhr-small rwf-muted rwf-pl-mbars-none', text: '–'}));
    return el('tr', {className: 'rwf-pl-mbar-row'}, [el('td', {colspan: 7}, [lane])]);
  };

  RW.Planner = Planner;

  function init() {
    Array.prototype.forEach.call(document.querySelectorAll('[data-rwf-alloc-form]'), initAllocationForm);
    Array.prototype.forEach.call(document.querySelectorAll('[data-rwf-planning]'), function (root) {
      root.rwfPlanner = new Planner(root);
    });
  }

  if (document.readyState === 'loading') document.addEventListener('DOMContentLoaded', init);
  else init();
})();
