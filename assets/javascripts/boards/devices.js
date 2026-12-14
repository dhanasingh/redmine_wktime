(() => {
  const { buildBoard } = window.WkBoard;

  buildBoard({
    page: '.controller-wkdevices.action-index',
    layout: 'record',
    table: '#content table.list',
    statusFilter: 'select#status',
    statusColors: { new: 'blue', approved: 'green', rejected: 'red' },
    columns: { col0: 'user', col1: 'device_id', col2: 'brand', col3: 'model', col4: 'os_version', col5: 'status', col6: 'last_login' },
    card: c => ({
      meta: [[c.text('brand'), c.text('model')].filter(Boolean).join(' ')],
      details: ['device_id', 'os_version'].map(key => [c.label(key), c.text(key)]),
      by: c.text('last_login'),
      byTitle: c.label('last_login')
    })
  });
})();
