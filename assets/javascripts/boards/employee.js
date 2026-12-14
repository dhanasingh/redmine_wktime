(() => {
  const { buildBoard } = window.WkBoard;

  buildBoard({
    page: '.controller-wkuser.action-index',
    layout: 'record',
    columns: { col2: 'supervisor', col3: 'role', col4: 'join_date' },
    card: c => ({
      meta: [c.text('role')],
      details: ['email', 'supervisor'].map(key => [c.label(key), c.text(key)]),
      by: c.text('join_date') && `${c.label('join_date')}: ${c.text('join_date')}`
    })
  });
})();
