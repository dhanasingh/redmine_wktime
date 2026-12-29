(() => {
  const { buildBoard, APPROVAL_COLORS } = window.WkBoard;

  buildBoard({
    page: '.controller-rmincident.action-index',
    layout: 'record',
    statusFilter: 'select#incident_status',
    statusColors: APPROVAL_COLORS,
    titleKey: 'resident',
    columns: { col0: 'incident_date', col1: 'resident', col2: 'incident_type', col3: 'location', col4: 'status' },
    card: c => ({
      meta: [c.text('incident_type')],
      details: ['incident_date', 'location'].map(key => [c.label(key), c.text(key)]),
      actionLabel: c.text('incident_date')
    })
  });
})();
