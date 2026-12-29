(() => {
  const { buildBoard, splitValue } = window.WkBoard;

  buildBoard({
    page: '.controller-wkattendance.action-clockindex',
    layout: 'approval',
    skip: () => $('#mapContainer').length > 0,
    columns: { col2: 'clock_in', col3: 'clock_out', col5: 'device' },
    card: c => ({
      muted: $(c.row).hasClass('locked'),
      meta: [c.text('start_date')],
      amount: splitValue(c.text('hours')).number.toFixed(2),
      amountTitle: c.label('hours'),
      period: [c.text('clock_in'), c.text('clock_out')].filter(Boolean).join(' – '),
      by: c.text('device') && `${c.label('device')}: ${c.text('device')}`,
      actionLabel: c.text('start_date')
    })
  });
})();
