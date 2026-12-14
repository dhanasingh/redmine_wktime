(() => {
  const { buildBoard } = window.WkBoard;

  buildBoard({
    page: '.controller-wkcontract.action-index',
    layout: 'record',
    card: c => ({
      meta: [c.text('type'), c.text('project')],
      details: ['contract_number', 'start_date', 'end_date'].map(key => [c.label(key), c.text(key)]),
      actionLabel: c.text('contract_number')
    })
  });
})();
