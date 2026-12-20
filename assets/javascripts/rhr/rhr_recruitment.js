/* RedmineKit HR - recruitment board (original work). Progressive
 * enhancement: cards can be dragged between columns; the drop submits the
 * card's existing "move" form, which also works without JavaScript and
 * with the keyboard. */
(function () {
  'use strict';

  function setup(board) {
    var dragged = null;
    board.querySelectorAll('.rrec-card').forEach(function (card) {
      var form = card.querySelector('.rrec-move');
      if (!form) { return; }
      card.setAttribute('draggable', 'true');
      card.addEventListener('dragstart', function (e) {
        dragged = card;
        e.dataTransfer.effectAllowed = 'move';
        try { e.dataTransfer.setData('text/plain', ''); } catch (err) { /* old browsers */ }
      });
      card.addEventListener('dragend', function () { dragged = null; });
    });
    board.querySelectorAll('.rrec-column').forEach(function (column) {
      var stageId = (column.getAttribute('aria-labelledby') || '').replace('rrec-col-', '');
      column.addEventListener('dragover', function (e) {
        if (!dragged) { return; }
        e.preventDefault();
        column.classList.add('rrec-drop');
      });
      column.addEventListener('dragleave', function () { column.classList.remove('rrec-drop'); });
      column.addEventListener('drop', function (e) {
        column.classList.remove('rrec-drop');
        if (!dragged) { return; }
        e.preventDefault();
        var form = dragged.querySelector('.rrec-move');
        var select = form && form.querySelector('select[name="stage_id"]');
        if (!select || select.value === stageId) { return; }
        select.value = stageId;
        form.submit();
      });
    });
  }

  function init() {
    document.querySelectorAll('.rrec-board').forEach(setup);
  }

  if (document.readyState === 'loading') {
    document.addEventListener('DOMContentLoaded', init);
  } else {
    init();
  }
}());
