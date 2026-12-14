(() => {
  const { buildBoard } = window.WkBoard;

  buildBoard({
    page: '.controller-wkcrmaccount.action-index, .controller-wksupplieraccount.action-index',
    layout: 'record',
    titleKey: 'acc_name',
    columns: { col3: 'address', col4: 'phone' },
    card: c => ({
      meta: [[c.text('city'), c.text('country')].filter(Boolean).join(', ')],
      details: ['acc_number', 'phone', 'address', 'location_name'].map(key => [c.label(key), c.text(key)])
    })
  });
})();
