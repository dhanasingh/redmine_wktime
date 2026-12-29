(() => {
  const { buildBoard } = window.WkBoard;

  buildBoard({
    page: '.controller-wkcrmcontact.action-index, .controller-wksuppliercontact.action-index',
    layout: 'record',
    columns: { col4: 'email', col5: 'phone' },
    card: c => ({
      meta: [c.text('title'), c.text('acc_name')],
      details: ['email', 'phone', 'location_name'].map(key => [c.label(key), c.text(key)]),
      by: [c.text('assigned_user_id'), c.text('updated_at')].filter(Boolean).join(' · '),
      byTitle: [c.label('assigned_user_id'), c.label('updated_at')].join(' · ')
    })
  });
})();
