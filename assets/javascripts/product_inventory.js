// "Save & Add Item" on the new-product page: saves the product without
// leaving the page, collapses its details, then loads the item screen's own form
// (wkproductitem / wkasset edit, embedded) below it, so the item is saved with
// that screen's logic, after which the browser returns to the product list.
var wkProductInventory = (function ($) {
  var itemFormOpen = false;

  function showMessage(target, type, text) {
    var $box = $('<div>').addClass('flash ' + type);
    String(text).split('\n').forEach(function (line, i) {
      if (i) $box.append('<br>');
      $box.append(document.createTextNode(line));
    });
    $(target).empty().append($box);
    $box[0].scrollIntoView({block: 'nearest'});
  }

  // Only types with an item screen (inventory, asset, or untyped) get the
  // button. While the item form is open the product is already saved, so both
  // product buttons are hidden; the item form's Save finishes the flow.
  function toggleAddItemButton() {
    var $button = $('#wk-product-add-item');
    var types = $button.data('item-types') || [];
    $button.toggle(!itemFormOpen && types.indexOf($('#product_type').val() || '') !== -1);
    $('#product_form input[type=submit]').toggle(!itemFormOpen);
  }

  function setDetailsCollapsed(collapsed) {
    var $details = $('#wk-product-details');
    if ($details.hasClass('collapsed') !== collapsed) toggleFieldset($details.children('legend')[0]);
  }

  // Called by the product save response.
  function productSaved() {
    itemFormOpen = true;
    toggleAddItemButton();
    setDetailsCollapsed(true);
  }

  function productSaveFailed() {
    setDetailsCollapsed(false);
  }

  function openNewItem() {
    var url = $('#wk-product-inventory-section').data('new-url');
    if (url) $.ajax({url: url, dataType: 'script'});
  }

  function itemFormLoaded() {
    var $container = $('#wk-product-item-form');
    $('#wk-product-item-messages').empty();
    if (typeof window.wkInitProductQuickReferences === 'function') window.wkInitProductQuickReferences($container);
    if ($container.length) $container[0].scrollIntoView({behavior: 'smooth', block: 'start'});
  }

  $(document).on('change', '#product_type', toggleAddItemButton);
  $(toggleAddItemButton);

  $(document).on('click', '#wk-product-add-item', function () {
    var $button = $(this);
    var form = document.getElementById('product_form');
    if (form.reportValidity && !form.reportValidity()) return;
    $button.prop('disabled', true);
    $.ajax({url: form.action, type: 'POST', data: $(form).serialize(), dataType: 'script'})
      .fail(function () { showMessage('#wk-product-messages', 'error', $button.data('error-message')); })
      .always(function () { $button.prop('disabled', false); });
  });

  return {showMessage: showMessage, openNewItem: openNewItem, itemFormLoaded: itemFormLoaded,
          productSaved: productSaved, productSaveFailed: productSaveFailed};
})(jQuery);
// Brand and Model sections on the product edit page: the "New" links open a
// popup that creates the record through wkproduct#create_reference and adds it
// to the section's list.
(function ($) {
  // Themes with Fomantic UI wrap selects in a div.ui.dropdown that must be refreshed.
  function refreshDropdown($select) {
    var $dropdown = $.fn.dropdown ? $select.parent('div.ui.dropdown') : $();
    if ($dropdown.length) $dropdown.dropdown('refresh');
    return $dropdown;
  }

  function resetDialog($dialog) {
    $dialog.find('input, textarea').val('');
    $dialog.find('select').each(function () {
      var $select = $(this).val('');
      var $dropdown = refreshDropdown($select);
      if ($dropdown.length) $dropdown.dropdown('clear');
    });
    $dialog.find('.wk-product-quick-errors').hide().empty();
  }

  function showError($dialog, message) {
    $dialog.find('.wk-product-quick-errors').text(message).show();
  }

  function editLink(url, content, title) {
    return $('<a></a>').attr({href: url, title: title}).append(content);
  }

  // Adds the new record to its list, using the same columns the page renders.
  function addRow($dialog, data, result) {
    var $list = $('#' + $dialog.data('list'));
    var url = String($list.data('edit-url')).split('__ID__').join(result.id)
      .split('__BRAND__').join(data.brand_id || '');
    var title = $dialog.data('edit-title');
    var $row = $('<tr></tr>');
    var cell = function () { return $('<td class="lbl-txt-align"></td>').appendTo($row); };
    cell().text(result.id);
    cell().append(editLink(url, document.createTextNode(result.label), title));
    if (data.kind === 'model') {
      cell().text($dialog.find('select[name=brand_id] option:selected').text());
    }
    cell().text(data.description);
    var $icon = $($('#wk-product-edit-icon').html());
    $('<td align="center"></td>').append(editLink(url, $icon, title)).appendTo($row);
    $list.find('tbody').append($row);
    $list.siblings('.nodata').hide();

    // A new brand can be picked for a new model straight away.
    if (data.kind === 'brand') {
      var $brandSelect = $('#wk-product-model-dialog select[name=brand_id]');
      $brandSelect.append(new Option(result.label, result.id));
      refreshDropdown($brandSelect);
    }
  }

  function save($dialog) {
    var data = {
      kind: $dialog.data('kind'),
      product_id: $dialog.data('product-id'),
      name: $.trim($dialog.find('.wk-product-ref-name').val()),
      description: $.trim($dialog.find('.wk-product-ref-description').val())
    };
    // The theme's dropdown moves the class onto a wrapper div, so find the select by name.
    var isModel = data.kind === 'model';
    if (isModel) data.brand_id = $dialog.find('select[name=brand_id]').val();
    if (!data.name || (isModel && !data.brand_id)) {
      showError($dialog, $dialog.data('required-message'));
      return;
    }

    var $buttons = $dialog.closest('.ui-dialog').find('.ui-dialog-buttonpane button').prop('disabled', true);
    $.ajax({
      url: $dialog.data('url'),
      type: 'POST',
      dataType: 'json',
      data: data,
      headers: {'X-CSRF-Token': $('meta[name="csrf-token"]').attr('content')}
    }).done(function (result) {
      addRow($dialog, data, result);
      $dialog.dialog('close');
    }).fail(function (xhr) {
      var errors = (xhr.responseJSON && xhr.responseJSON.errors) || [$dialog.data('error-message')];
      showError($dialog, errors.join(' '));
    }).always(function () {
      $buttons.prop('disabled', false);
    });
  }

  $(function () {
    $('.wk-product-ref-dialog').each(function () {
      var $dialog = $(this);
      var buttons = {};
      buttons[$dialog.data('create-label')] = function () { save($dialog); };
      buttons[$dialog.data('cancel-label')] = function () { $dialog.dialog('close'); };
      $dialog.dialog({
        autoOpen: false,
        modal: true,
        width: 420,
        buttons: buttons,
        open: function () {
          resetDialog($dialog);
          if (typeof window.initDropdownUI === 'function') window.initDropdownUI($dialog);
        }
      });
      // Enter in the name field creates the record.
      $dialog.find('form').on('submit', function (event) {
        event.preventDefault();
        save($dialog);
      });
    });

    $(document).on('click', '.wk-product-ref-new', function (event) {
      event.preventDefault();
      $('#' + $(this).data('dialog')).dialog('open');
    });
  });
})(jQuery);
