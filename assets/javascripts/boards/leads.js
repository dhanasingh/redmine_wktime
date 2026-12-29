(() => {
  const { buildBoard, LEAD_COLORS } = window.WkBoard;

  buildBoard({
    page: '.controller-wklead.action-index',
    layout: 'record',
    statusFilter: 'select#status',
    statusColors: LEAD_COLORS,
    titleKey: 'lead_name',
    columns: { col4: 'phone', col5: 'email' },
    card: c => ({
      meta: [c.text('acc_name'), c.text('location_name')],
      details: ['phone', 'email'].map(key => [c.label(key), c.text(key)]),
      by: [c.text('updated_by_user_id'), c.text('updated_at').slice(0, 10)].filter(Boolean).join(' · '),
      byTitle: [c.label('updated_by_user_id'), c.label('updated_at')].join(' · ')
    })
  });
})();
