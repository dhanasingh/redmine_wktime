(() => {
  const { buildBoard, LEAD_COLORS } = window.WkBoard;

  buildBoard({
    page: '.controller-wkreferrals.action-index',
    layout: 'record',
    statusFilter: 'select#status',
    statusColors: LEAD_COLORS,
    titleKey: 'lead_name',
    columns: { col3: 'degree' },
    card: c => ({
      meta: [[c.text('degree'), c.text('pass_out')].filter(Boolean).join(' · '), c.text('location_name')],
      details: [[c.label('referred_by'), c.text('referred_by')]]
        .concat(c.columns.filter(col => /^col\d+$/.test(col.key)).map(col => [col.label, c.text(col.key)]))
    })
  });
})();
