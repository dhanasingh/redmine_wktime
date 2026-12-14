(() => {
  const { buildBoard, isChecked } = window.WkBoard;

  buildBoard({
    page: '.controller-wkaccountproject.action-index',
    layout: 'record',
    columns: { col4: 'apply_tax', col5: 'itemized_bill', col6: 'include_expense' },
    card: c => ({
      meta: [c.text('type'), c.text('project')],
      details: [[c.label('billing_type'), c.text('billing_type')],
        ...['apply_tax', 'itemized_bill', 'include_expense'].filter(key => isChecked(c.cells[key])).map(key => [c.label(key), '✓'])]
    })
  });
})();
