/* RedmineKit HR – expense item form: shows amount/currency or quantity
   depending on the category kind (standard, mileage, per diem). Without
   JavaScript every field stays visible and the server uses the right ones. */
(function () {
  'use strict';
  function update(form) {
    var select = form.querySelector('[data-rexp-category]');
    if (!select) return;
    var option = select.options[select.selectedIndex];
    var kind = option ? option.getAttribute('data-kind') || 'standard' : 'standard';
    form.querySelectorAll('[data-rexp-kind]').forEach(function (el) {
      var kinds = el.getAttribute('data-rexp-kind').split(' ');
      el.hidden = kinds.indexOf(kind) === -1;
    });
  }
  function init() {
    document.querySelectorAll('[data-rexp-item]').forEach(function (form) {
      update(form);
      var select = form.querySelector('[data-rexp-category]');
      if (select) select.addEventListener('change', function () { update(form); });
    });
  }
  if (document.readyState === 'loading') document.addEventListener('DOMContentLoaded', init); else init();
})();
