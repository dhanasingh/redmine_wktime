// Delegated handlers for the views: markup carries data-wk-action (and the
// optional data-wk-* arguments) instead of an inline onclick / onchange
// attribute. The named functions are the existing page-level handlers.
(function () {
  function call(name, el, e) {
    var fn = window[name];
    if (typeof fn === 'function') { fn(el, e); }
  }

  var clicks = {
    'toggle-fieldset': function (el) { call('toggleFieldset', el); },
    // Closing a dialog hands focus back to the button that opened it, which fires
    // focusin there, so the map entry must only run on real clicks.
    'open-dialog': function (el, e) {
      if (e && e.type !== 'click') { return; }
      var dialog = document.getElementById(el.getAttribute('data-wk-target'));
      if (dialog && typeof dialog.showModal === 'function' && !dialog.open) { dialog.showModal(); }
    },
    'close-dialog': function (el, e) {
      if (e && e.type !== 'click') { return; }
      var dialog = el.closest ? el.closest('dialog') : null;
      if (dialog) { dialog.close(); }
    },
    'toggle-fieldset-resize': function (el) { call('toggleFieldset', el); call('resizeAjaxModal', el); },
    'period-range-mode': function () {
      ['from', 'to'].forEach(function (id) { var f = document.getElementById(id); if (f) { f.disabled = true; } });
      var p = document.getElementById('period'); if (p) { p.disabled = false; }
    },
    'period-custom-mode': function () {
      ['from', 'to'].forEach(function (id) { var f = document.getElementById(id); if (f) { f.disabled = false; } });
      var p = document.getElementById('period'); if (p) { p.disabled = true; }
    },
    'period-select-focus': function () {
      var r = document.getElementById('period_type_1'); if (r) { r.checked = true; }
    },
    'date-range-validation': function (el) {
      if (typeof window.dateRangeValidation === 'function') {
        window.dateRangeValidation(el.getAttribute('data-wk-from') || 'from', el.getAttribute('data-wk-to') || 'to');
      }
    },
    'open-report-popup': function () { call('openReportPopup'); },
    'period-custom': function () {
      var box = document.getElementById('period_type_2');
      if (box) { box.checked = true; }
    },
    'row-index': function (el) { window.row_id = el.rowIndex; },
    'progrp-project-mode': function (el) { progrpRadio(el, true); },
    'progrp-group-mode': function (el) { progrpRadio(el, false); },
    'submit-new-invoice': function (el, e) {
      if (typeof window.submitNewInvoiceForm === 'function') {
        if (window.submitNewInvoiceForm(el.getAttribute('data-wk-acc-billing') === 'true') === false) { e.preventDefault(); }
      }
    },
    'validate-hr': function (el) {
      if (typeof window.validateHr !== 'function') { return; }
      var ids = JSON.parse(el.getAttribute('data-wk-ids') || '[]');
      if (el.getAttribute('data-wk-flag') === 'true') { ids.push(true); }
      window.validateHr(el, parseInt(el.getAttribute('data-wk-idx'), 10), ids);
    },
    'act-related-dd': function (el) {
      if (typeof window.actRelatedDd !== 'function') { return; }
      var args = [el.getAttribute('data-wk-user'),
                  el.getAttribute('data-wk-parent-project') === 'true',
                  el.getAttribute('data-wk-blank-type') === 'true',
                  el.getAttribute('data-wk-account'),
                  el.getAttribute('data-wk-contact'),
                  el.getAttribute('data-wk-flag') === 'true'];
      if (el.hasAttribute('data-wk-load-invoice')) {
        args.push(el.getAttribute('data-wk-load-invoice') === 'true');
        args.push(el.getAttribute('data-wk-si-dd') || '');
      }
      window.actRelatedDd.apply(window, args);
    },
    'submit-form-id': function (el, e) {
      var f = document.getElementById(el.getAttribute('data-wk-form'));
      if (f) { e.preventDefault(); f.submit(); }
    },
    'href-url': function (el) { window.location.href = el.getAttribute('data-wk-url'); },
    'validate-total': function (el) {
      if (typeof window.validateTotal === 'function') {
        window.validateTotal(el, el.getAttribute('data-wk-index'),
                              el.getAttribute('data-wk-max'));
      }
    },
    'parent-changed-submit': function (el) {
      if (typeof window.parentChanged === 'function') { window.parentChanged(el.getAttribute('data-wk-user')); }
      if (typeof window.submitFiletrForm === 'function') { window.submitFiletrForm(); }
    },
    'payment-item-total': function (el) {
      if (typeof window.paymentItemTotal === 'function') {
        window.paymentItemTotal(el.getAttribute('data-wk-table'), el.getAttribute('data-wk-amount'), el.getAttribute('data-wk-total'));
      }
    },
    'submit-payment-item-form': function (el, e) {
      if (typeof window.submitPaymentItemForm === 'function') {
        if (window.submitPaymentItemForm() === false) { e.preventDefault(); }
      }
    },
    'txn-add-row': function (el) {
      if (typeof window.txnAddrowValidation === 'function') { window.txnAddrowValidation(el.getAttribute('data-wk-table')); }
    },
    'acc-proj-changed-cond': function (el) {
      if (el.getAttribute('data-wk-only-if') === 'true' && typeof window.accProjChanged === 'function') {
        window.accProjChanged(el.getAttribute('data-wk-user'), el.id, true, el.getAttribute('data-wk-blank'));
      }
    },
    'product-asset-changed': function (el) {
      if (typeof window.productAssetChanged === 'function') {
        window.productAssetChanged(el.id, 'inventory_item_id', el.getAttribute('data-wk-user'), false);
      }
    },
    'validate-member': function (el, e) {
      if (typeof window.validateMember === 'function') { if (window.validateMember() === false) { e.preventDefault(); } }
    },
    'billing-filter-radio': function (el) {
      var mode = el.getAttribute('data-wk-mode');
      var ids = ['contact_id', 'account_id', 'lead_id'];
      var modeMap = { '1': [], '2': ['contact_id'], '3': ['account_id'], '4': ['lead_id'] };
      ids.forEach(function (id) {
        var node = document.getElementById(id);
        if (node) { node.disabled = modeMap[mode].indexOf(id) === -1; }
      });
      if (mode !== '1' && el.getAttribute('data-wk-load-po') === 'true' &&
          typeof window.rfqTOQuoteChanged === 'function') {
        window.rfqTOQuoteChanged(el.getAttribute('data-wk-user'), 'po_id');
      }
      if (typeof window.getprojects === 'function') {
        window.getprojects(el, el.getAttribute('data-wk-pjt'), el.getAttribute('data-wk-load-si'));
      }
    },
    'billing-select-changed': function (el) {
      if (el.getAttribute('data-wk-pjt') === 'true' && typeof window.accProjChanged === 'function') {
        window.accProjChanged('', el.id, false, el.getAttribute('data-wk-blank'));
      }
      if (el.getAttribute('data-wk-load-si') === 'true' && typeof window.getSupplierInvoice === 'function') {
        window.getSupplierInvoice(el.getAttribute('data-wk-user'), 'si_id');
      }
      if (el.getAttribute('data-wk-load-po') === 'true' && typeof window.rfqTOQuoteChanged === 'function') {
        window.rfqTOQuoteChanged(el.getAttribute('data-wk-user'), 'po_id');
      }
    },
    'invoice-add-row': function (el) {
      if (typeof window.invoiceAddRow === 'function') {
        window.invoiceAddRow(el.getAttribute('data-wk-table'), el.getAttribute('data-wk-totalrow'));
      }
    },
    'invoice-delete-rows': function (el) {
      if (typeof window.deleteAllRows === 'function') {
        window.deleteAllRows(el.getAttribute('data-wk-table'), el.getAttribute('data-wk-totalrow'));
      }
    },
    'save-entity': function (el, e) {
      if (typeof window.saveEntity === 'function') { if (window.saveEntity() === false) { e.preventDefault(); } }
    },
    'submit-receipt-form': function (el, e) {
      if (typeof window.submitReceiptForm === 'function') { if (window.submitReceiptForm() === false) { e.preventDefault(); } }
    },
    'show-or-hide-fc': function (el) {
      if (typeof window.showorHide === 'function') { window.showorHide(el.value === 'FC', el.getAttribute('data-wk-target'), null); }
    },
    'show-or-hide-checked': function (el) {
      if (typeof window.showorHide === 'function') { window.showorHide(el.checked === true, el.getAttribute('data-wk-target'), null); }
    },
    'add-row-project-changed': function (el, e) {
      e.preventDefault();
      if (typeof window.addRow === 'function') { window.addRow(); }
      if (typeof window.projectChanged === 'function') {
        window.projectChanged(document.getElementsByName('time_entry[][project_id]'), 0);
      }
    },
    'show-notes': function (el, e) {
      if (typeof window.showNotes === 'function') { if (window.showNotes(el.getAttribute('data-wk-msg')) === false) { e.preventDefault(); } }
    },
    'validate-min-hour': function (el, e) {
      if (typeof window.validateMinhour === 'function') {
        var ok = window.validateMinhour(el.getAttribute('data-wk-max'), el.getAttribute('data-wk-min'),
                                       el.getAttribute('data-wk-nonworking'), el.getAttribute('data-wk-min-week'),
                                       el.getAttribute('data-wk-max-week'), el.getAttribute('data-wk-default'));
        if (ok === false) { e.preventDefault(); }
      }
    },
    'log-hide-details': function (el) { call('hideLogDetails', el.getAttribute('data-wk-user')); },
    'log-location-changed': function (el) {
      if (typeof window.productChanged === 'function') {
        window.productChanged('product', 'product_item', el.getAttribute('data-wk-user'), true, false, 'log_type', 'location_id');
      }
    },
    'log-product-changed': function (el) {
      if (typeof window.productChanged === 'function') {
        window.productChanged(el.id, 'product_item', el.getAttribute('data-wk-user'), true, false, 'log_type', 'location_id');
      }
    },
    'log-item-changed': function (el) {
      if (typeof window.productItemChanged === 'function') {
        window.productItemChanged(el.id, 'product_quantity', 'product_cost_price', 'product_sell_price', el.getAttribute('data-wk-user'), 'log_type');
      }
    },
    'log-price-total': function (el) {
      if (typeof window.updateTotal === 'function') {
        window.updateTotal(el.id, 'product_sell_price', 'total', 'spcurrency');
      }
    },
    'log-quantity-total': function (el) {
      if (typeof window.updateTotal === 'function') {
        window.updateTotal(el.id, 'product_quantity', 'total', 'spcurrency');
      }
    },
    'validate-min-max-hours': function (el) {
      if (typeof window.ValidateMinMaxHours === 'function') {
        window.ValidateMinMaxHours(el.id, el.getAttribute('data-wk-msg'));
      }
    },
    'update-cust-fld-dd': function (el) {
      if (typeof window.updateCustFldDD === 'function') {
        window.updateCustFldDD(el, el.getAttribute('data-wk-target'));
      }
    },
    'schedule-day-off': function (el) {
      if (typeof window.showordisable === 'function') {
        window.showordisable(el.checked === true, el.getAttribute('data-wk-target'));
      }
    },
    'stop-propagation': function (el, e) { e.stopPropagation(); },
    'group-name-edit': function (el, e) { e.stopPropagation(); call('activateGroupNameEdit', el); },
    'delete-group': function (el, e) { e.stopPropagation(); call('DeleteGroup', el); },
    'scroll-settings': function (el) { call('edScrollToSettings', el); },
    'add-survey-group': function () { call('addSurveyGroup'); },
    'add-ungrouped-question': function (el) { call('addUngroupedQues', el); },
    'toggle-collapse': function (el) { call('edToggleCollapse', el.parentElement); },
    'delete-question': function (el) { call('DeleteQuestion', el); },
    'add-followup': function (el) { call('addFollowUpQuestion', el); },
    'remove-followup': function (el) { call('removeFollowUpLink', el); },
    'add-choice': function (el) { call('addChoiceRow', el); },
    'delete-choice': function (el) { call('DeleteChoice', el); },
    'toggle-affix': function (el) { call('toggleAffix', el); },
    'move-tab-left': function (el, e) { e.preventDefault(); call('moveTabLeft', el); },
    'move-tab-right': function (el, e) { e.preventDefault(); call('moveTabRight', el); },
    'add-dependent': function () { call('addDependent'); },
    'open-provider-modal': function () { call('openCustomProviderModal'); },
    'close-provider-modal': function () { call('closeCustomProviderModal'); },
    'save-provider': function () { call('saveCustomProvider'); },
    'move-across': function (el) {
      if (typeof window.listbox_moveacross === 'function') {
        window.listbox_moveacross(el.getAttribute('data-wk-from'), el.getAttribute('data-wk-to'));
      }
    },
    'pay-invoices': function () { call('paySelectedInvoices'); },
    'crm-bulk-submit': function () { call('wkCrmBulkSubmit'); },
    'submit-form': function (el) { if (el.form) { el.form.submit(); } },
    'payroll-submit': function () { call('payrollFormSubmission', true); },
    'payroll-preview': function () { call('payrollFormSubmission', false); },
    'crm-bulk-mail': function () { call('wkCrmBulkMail'); },
    'confirm': function (el, e) {
      var text = el.getAttribute('data-wk-confirm') || '';
      if (text !== '' && !window.confirm(text)) { e.preventDefault(); e.stopPropagation(); }
    },
    'used-serial': function (el, e) { if (call('getUsedSerialNumber', el) === false) { e.preventDefault(); } },
    'prevent-default': function (el, e) { e.preventDefault(); },
    'call': function (el) { callWithArg(el); },
    'call-value': function (el) { callWithArg(el, el.value); },
    'select-self': function (el) { if (typeof el.select === 'function') { el.select(); } },
    'call-args': function (el) { callArgs(el); },
    'reset-show-on-map-submit': function (el, e) {
      e.preventDefault();
      var box = document.getElementById('show_on_map');
      if (box) { box.checked = false; }
      var f = document.getElementById('query_form');
      if (f) { f.submit(); }
    }
  };

  function progrpRadio(el, projectMode) {
    var user = el.getAttribute('data-wk-user');
    if (typeof window.progrpChanged === 'function') { window.progrpChanged(el, user, true); }
    function set(id, disabled) { var n = document.getElementById(id); if (n) { n.disabled = disabled; } }
    set('user_id', false);
    set('group_id', projectMode ? true : false);
    set('project_id', projectMode ? false : true);
    if (el.getAttribute('data-wk-reporters') === 'true') {
      var r = document.querySelector('.reportersDD');
      if (r) { r.disabled = true; }
    }
  }

  function callArgs(el) {
    var fn = window[el.getAttribute('data-wk-fn')];
    if (typeof fn !== 'function') { return; }
    var args = JSON.parse(el.getAttribute('data-wk-args') || '[]').map(function (a) {
      if (a === '$user') { return el.getAttribute('data-wk-user'); }
      if (a === '$value') { return el.value; }
      if (a === '$id') { return el.id; }
      if (a === '@self') { return el; }
      return a;
    });
    fn.apply(window, args);
  }

  function callWithArg(el, value) {
    var fn = window[el.getAttribute('data-wk-fn')];
    if (typeof fn !== 'function') { return; }
    var arg = el.getAttribute('data-wk-arg');
    if (arg === 'id') { fn(el.id); }
    else if (arg === 'self') { fn(el); }
    else if (arg === 'value') { fn(value === undefined ? el.value : value); }
    else { fn(); }
  }

  var changes = {
    'call': function (el) { callWithArg(el); },
    'submit-form': function (el) { if (el.form) { el.form.submit(); } },
    'question-type-changed': function (el) { call('questionTypeChanged', el); },
    'show-factor': function (el) { call('showFactor', el); },
    'show-hide-div': function () { call('showAndHideDiv'); },
    'toggle-fx-key': function () { call('toggleFxApiKeyField'); },
    'rfq-to-quote': function (el) {
      if (typeof window.rfqTOQuoteChanged === 'function') {
        window.rfqTOQuoteChanged(el.getAttribute('data-wk-user'), el.getAttribute('data-wk-target'));
      }
    },
    'grp-changed': function (el) {
      if (typeof window.grpChanged === 'function') {
        window.grpChanged(el, el.getAttribute('data-wk-user'), true);
      }
    },
    'proj-changed': function (el) {
      if (typeof window.projChanged === 'function') {
        window.projChanged(el, el.getAttribute('data-wk-user'), true);
      }
    },
    'set-value': function (el) {
      var target = document.getElementById(el.getAttribute('data-wk-target'));
      if (target) { target.value = el.value; }
    },
    'next-sibling-flag': function (el) {
      var next = el.nextElementSibling;
      if (next) {
        next.textContent = el.checked === true ?
          (el.getAttribute('data-wk-on') || '') : (el.getAttribute('data-wk-off') || '');
      }
    },
    'survey-points-changed': function () {
      call('updateTotalPoints');
      call('handleFollowUpVisibility');
    },
    'period-select-submit': function (el) {
      var r = document.getElementById('period_type_1');
      if (r) { r.checked = true; }
      if (el.form) { el.form.submit(); }
    },
    'period-select-report': function (el) {
      var r = document.getElementById('period_type_1');
      if (r) { r.checked = true; }
      if (typeof window.openReportPopup === 'function') { window.openReportPopup(); }
    },
    'period-change': function (el) {
      if (typeof window.handlePeriodChange === 'function') {
        window.handlePeriodChange(el.value, el.form);
      }
    },
    'project-changed-row': function (el) {
      if (typeof window.projectChanged === 'function') {
        window.projectChanged(el, el.getAttribute('data-wk-row'));
      }
    },
    'product-item-changed': function (el) {
      if (typeof window.itemChanged === 'function') { window.itemChanged(el.value); }
    },
    'product-changed-fields': function (el) {
      if (typeof window.productChanged !== 'function') { return; }
      var fields = JSON.parse(el.getAttribute('data-wk-fields') || '[]');
      var user = el.getAttribute('data-wk-user');
      fields.forEach(function (f) {
        window.productChanged(el.id, f[0], user, f[1] === true, f[2] === true, null, null);
      });
      if (el.getAttribute('data-wk-uom') === 'true' && typeof window.setUOMValue === 'function') {
        window.setUOMValue(el.id);
      }
    },
    'set-disabled': function (el) {
      (el.getAttribute('data-wk-disable') || '').split(',').forEach(function (id) {
        if (id === '') { return; }
        var n = document.getElementById(id);
        if (n) { n.disabled = true; }
      });
      (el.getAttribute('data-wk-enable') || '').split(',').forEach(function (sel) {
        if (sel === '') { return; }
        var nodes = document.querySelectorAll(sel);
        Array.prototype.forEach.call(nodes, function (n) { n.disabled = false; });
      });
    },
    'validate-hr-arg': function (el) {
      if (typeof window.validateHr === 'function') {
        window.validateHr(el, parseInt(el.getAttribute('data-wk-idx'), 10));
      }
    },
    'location-changed': function (el) {
      if (typeof window.locationChanged === 'function') {
        window.locationChanged(el.id, el.getAttribute('data-wk-user'));
      }
    },
    'product-changed-row': function (el) {
      if (typeof window.productChanged !== 'function') { return; }
      window.productChanged(el.id, el.getAttribute('data-wk-target'), el.getAttribute('data-wk-user'),
                            el.getAttribute('data-wk-true') === 'true',
                            el.getAttribute('data-wk-attr') === 'true', null,
                            el.getAttribute('data-wk-loc') || null);
      if (el.getAttribute('data-wk-uom') === 'true' && typeof window.setUOMValue === 'function') {
        window.setUOMValue(el.id);
      }
    },
    'delivery-item-changed': function (el) {
      if (typeof window.deliveryitemChanged === 'function') { window.deliveryitemChanged(el.id); }
    },
    'call-args': function (el) { callArgs(el); },
    'call-json': function (el) { callArgs(el); },
    'product-changed-item': function (el) {
      if (typeof window.productChanged === 'function') {
        window.productChanged(el.id, 'product_item', el.getAttribute('data-wk-user'),
                              true, false, null, 'location_id');
      }
    }
  };

  var submits = {
    'txn-validate': function (el, e) {
      if (typeof window.txnformValidation === 'function' && window.txnformValidation() === false) { e.preventDefault(); }
    }
  };

  function handler(map, event) {
    var el = event.target;
    while (el && el !== document) {
      var name = el.getAttribute && el.getAttribute('data-wk-action');
      if (name && map[name]) { map[name](el, event); return; }
      el = el.parentElement;
    }
  }

  document.addEventListener('click', function (e) { handler(clicks, e); });
  document.addEventListener('change', function (e) { handler(changes, e); });
  document.addEventListener('focusin', function (e) { handler(clicks, e); });
  document.addEventListener('keyup', function (e) { handler(changes, e); });
  document.addEventListener('submit', function (e) { handler(submits, e); });
  document.addEventListener('input', function (e) { handler(changes, e); });
})();
