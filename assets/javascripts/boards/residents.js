(() => {
  const { buildBoard } = window.WkBoard;

  buildBoard({
    page: '.controller-rmresident.action-index',
    layout: 'record',
    titleKey: 'name',
    columns: { col0: 'name', col1: 'location', col2: 'apartment', col3: 'bed', col4: 'move_in', col5: 'move_out' },
    card: c => ({
      muted: !!c.text('move_out'),
      meta: [c.text('location')],
      details: ['apartment', 'bed', 'move_in', 'move_out'].map(key => [c.label(key), c.text(key)])
    })
  });
})();
