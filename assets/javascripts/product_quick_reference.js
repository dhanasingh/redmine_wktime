(function ($) {
  var QUICK_VALUE = '__quick_reference__';
  var REQUIRED_FIELDS = '.wk-product-quick-name, .wk-product-quick-short, .wk-product-quick-rate, .wk-product-quick-ledger-type';
  // Request param => field class; only the fields rendered for a kind are present.
  var EXTRA_FIELDS = {
    description: '.wk-product-quick-description',
    short_desc: '.wk-product-quick-short',
    rate_pct: '.wk-product-quick-rate',
    ledger_type: '.wk-product-quick-ledger-type'
  };

  // The select this quick-create form adds its new value to.
  function targetSelect($reference) {
    return $('#' + $reference.data('target'));
  }

  // Themes with Fomantic UI wrap the select in a div.ui.dropdown (the select also
  // gets the class, so match the div). Empty for themes using native selects.
  function dropdownFor($select) {
    return $.fn.dropdown ? $select.parent('div.ui.dropdown') : $();
  }

  // Fomantic moves a select's classes onto its div.ui.dropdown wrapper, so a
  // field class can match the wrapper; resolve it back to the inner select.
  function findFields($reference, selector) {
    return $reference.find(selector).map(function () {
      return $(this).is(':input') ? this : $(this).children('select')[0];
    });
  }

  function referenceFor(element) {
    return $(element).closest('.wk-product-reference-control').find('.wk-product-quick-reference');
  }

  function isQuickValue(value) {
    return Array.isArray(value) ? value.indexOf(QUICK_VALUE) !== -1 : value === QUICK_VALUE;
  }

  function closeQuickFields($reference) {
    $reference.find('.wk-product-quick-fields').prop('hidden', true);
    $reference.find('.wk-product-quick-open').attr('aria-expanded', 'false');
    $reference.find('.wk-product-quick-errors').prop('hidden', true).empty();
  }

  function toggleQuickFields($reference) {
    var $fields = $reference.find('.wk-product-quick-fields');
    var opening = $fields.prop('hidden');
    $('.wk-product-quick-reference').not($reference).each(function () {
      closeQuickFields($(this));
    });
    $fields.prop('hidden', !opening);
    // The theme skips selects that are hidden at page load and converts them
    // later from a MutationObserver, which can happen mid-click and swallow it
    // (the menu closes as soon as it is clicked). Convert them now they are visible.
    if (opening && typeof window.initDropdownUI === 'function') window.initDropdownUI($fields);
    $reference.find('.wk-product-quick-open').attr('aria-expanded', String(opening));
    var $dropdown = dropdownFor(targetSelect($reference));
    if ($dropdown.length) $dropdown.dropdown('hide');
    if (opening) $fields.find('.wk-product-quick-name').trigger('focus');
  }

  function resetQuickFields($reference) {
    var $fields = $reference.find('.wk-product-quick-fields');
    $fields.find('input, textarea').val('');
    $fields.find('select').each(function () {
      var $select = $(this).val('');
      var $dropdown = dropdownFor($select);
      if ($dropdown.length) $dropdown.dropdown('clear');
    });
  }

  // Return focus to the dropdown without letting showOnFocus reopen its menu.
  function focusWithoutOpening($dropdown) {
    var showOnFocus = $dropdown.dropdown('setting', 'showOnFocus');
    $dropdown.dropdown('setting', 'showOnFocus', false);
    $dropdown.trigger('focus');
    $dropdown.dropdown('setting', 'showOnFocus', showOnFocus);
    $dropdown.dropdown('hide');
  }

  // Add the created record to the select (and its Fomantic menu) and select it.
  function addAndSelect($select, result) {
    var option = new Option(result.label, result.id, false, true);
    var $quickOption = $select.find('option[value="' + QUICK_VALUE + '"]');
    if ($quickOption.length) $quickOption.before(option);
    else $select.append(option);
    $select.trigger('change');

    var $dropdown = dropdownFor($select);
    if (!$dropdown.length) return;
    var $menu = $dropdown.children('.menu');
    if (!$menu.children('.item[data-value="' + result.id + '"]').length) {
      var $item = $('<div class="item"></div>').attr('data-value', result.id).text(result.label);
      var $quickItem = $menu.children('.item[data-value="' + QUICK_VALUE + '"]');
      if ($quickItem.length) $item.insertBefore($quickItem);
      else $menu.append($item);
    }
    $dropdown.dropdown('refresh');
    $dropdown.dropdown('set selected', String(result.id));
  }

  // Dependent dropdowns (e.g. Model after a Brand change) are rebuilt from AJAX
  // data, which drops the "New ..." option; add it back after every rebuild.
  function keepQuickOption($reference, $select) {
    var label = $reference.data('option-label');
    if (!label || !window.MutationObserver) return;
    new MutationObserver(function () {
      if ($select.find('option[value="' + QUICK_VALUE + '"]').length) return;
      $select.append(new Option(label, QUICK_VALUE));
      var $dropdown = dropdownFor($select);
      if ($dropdown.length) $dropdown.dropdown('refresh');
    }).observe($select[0], {childList: true});
  }

  // Runs on page load and again for forms loaded later (the item form that the
  // product page opens below itself).
  function initQuickReferences(root) {
    $(root).find('.wk-product-quick-reference').each(function () {
      var $reference = $(this);
      if ($reference.data('wkQuickReady')) return;
      $reference.data('wkQuickReady', true);
      var control = $reference.closest('.wk-product-reference-control')[0];
      var $select = targetSelect($reference);
      $select.data('wkPreviousValue', $select.val());
      // Themes without Fomantic get a Select2 menu so the "New ..." entry can be
      // styled like the Fomantic one (single and multiple selects alike).
      if (!dropdownFor($select).length && $select.length &&
          $select.find('option[value="' + QUICK_VALUE + '"]').length) {
        if ($.fn.select2) {
          try {
            $select.select2({
              width: '100%',
              minimumResultsForSearch: Infinity,
              templateResult: function (data) {
                if (data.id !== QUICK_VALUE) return data.text;
                return $('<span class="wk-quick-select2-new"></span>').text(data.text);
              }
            });
          } catch (e) {
            if (window.console) console.warn('Select2 init failed for quick reference', e);
          }
        } else if (window.console) {
          console.warn('Select2 is not loaded; "New ..." entry stays unstyled');
        }
      }
      // The "New ..." menu entry is the only trigger; never show the extra link.
      $(control).addClass('wk-product-quick-menu-ready');
      keepQuickOption($reference, $select);

      // Handle a menu click before the dropdown treats the action as a value.
      control.addEventListener('click', function (event) {
        var item = event.target.closest('.item[data-value="' + QUICK_VALUE + '"]');
        if (!item || !control.contains(item)) return;
        event.preventDefault();
        event.stopPropagation();
        toggleQuickFields($reference);
      }, true);
    });
  }
  window.wkInitProductQuickReferences = initQuickReferences;

  $(function () {
    initQuickReferences(document);
  });

  // Picking the "New ..." option (e.g. by keyboard) restores the previous value and opens the form.
  $(document).on('change', '.wk-product-reference-control select', function () {
    var $select = $(this);
    var $reference = referenceFor(this);
    if (!$reference.length || this.id !== $reference.data('target') || $select.data('wkRestoring')) return;
    var value = $select.val();
    if (!isQuickValue(value)) {
      $select.data('wkPreviousValue', value);
      return;
    }

    // Use the remembered value: a plain click in a native multi-select drops the
    // other selections, so filtering the current value would lose them.
    var restored = $select.data('wkPreviousValue');
    $select.data('wkRestoring', true);
    $select.val(restored).trigger('change');
    var $dropdown = dropdownFor($select);
    if ($dropdown.length) {
      $dropdown.dropdown('clear');
      if (restored && restored.length) $dropdown.dropdown('set selected', restored);
    }
    $select.data('wkRestoring', false);
    toggleQuickFields($reference);
  });

  $(document).on('click', '.wk-product-quick-open', function (event) {
    event.preventDefault();
    toggleQuickFields($(this).closest('.wk-product-quick-reference'));
  });

  $(document).on('click', '.wk-product-quick-cancel', function () {
    closeQuickFields($(this).closest('.wk-product-quick-reference'));
  });

  // The fields sit inside the product form: Enter creates the record instead of
  // submitting the product, and Escape closes the panel.
  $(document).on('keydown', '.wk-product-quick-fields', function (event) {
    var $reference = $(this).closest('.wk-product-quick-reference');
    if (event.key === 'Escape') {
      event.preventDefault();
      closeQuickFields($reference);
    } else if (event.key === 'Enter' && event.target.tagName === 'INPUT') {
      event.preventDefault();
      $reference.find('.wk-product-quick-save').trigger('click');
    }
  });

  $(document).on('click', '.wk-product-quick-save', function () {
    var $button = $(this);
    var $reference = $button.closest('.wk-product-quick-reference');
    var $errors = $reference.find('.wk-product-quick-errors');

    $errors.prop('hidden', true).empty();
    var $invalid = findFields($reference, REQUIRED_FIELDS).filter(function () {
      return !String(this.value).trim() || !this.checkValidity();
    }).first();
    if ($invalid.length) {
      $errors.text($reference.data('required-message')).prop('hidden', false);
      $invalid.trigger('focus');
      return;
    }

    var data = {kind: $reference.data('kind'), name: $reference.find('.wk-product-quick-name').val().trim()};
    $.each(EXTRA_FIELDS, function (param, selector) {
      var $field = findFields($reference, selector);
      if ($field.length) data[param] = String($field.val() || '').trim();
    });
    // Values from the surrounding form, e.g. the product (and brand) a new model belongs to.
    $.each($reference.data('param-fields') || {}, function (param, id) {
      data[param] = $('#' + id).val() || '';
    });

    $button.prop('disabled', true);
    $.ajax({
      url: $reference.data('url'),
      type: 'POST',
      dataType: 'json',
      data: data,
      headers: {'X-CSRF-Token': $('meta[name="csrf-token"]').attr('content')}
    }).done(function (result) {
      var $select = targetSelect($reference);
      addAndSelect($select, result);
      resetQuickFields($reference);
      closeQuickFields($reference);
      // Wait for a theme that rebuilds its dropdown when options change, then
      // focus whichever dropdown (or native select) is current.
      setTimeout(function () {
        var $dropdown = dropdownFor($select);
        if ($dropdown.length) focusWithoutOpening($dropdown);
        else $select.trigger('focus');
      }, 0);
    }).fail(function (xhr) {
      var errors = (xhr.responseJSON && xhr.responseJSON.errors) || [$reference.data('error-message')];
      $errors.text(errors.join(' ')).prop('hidden', false);
    }).always(function () {
      $button.prop('disabled', false);
    });
  });
})(jQuery);
