(() => {
  const { buildBoard, barChart, splitValue, withUnit, dateRange, sumBy, APPROVAL_COLORS } = window.WkBoard;

  const dailyTotals = JSON.parse($('#wk-board-days').text() || '{}');
  const busiestDay = Math.max(0, ...Object.values(dailyTotals).flat());

  buildBoard({
    page: '.controller-wktime.action-index, .controller-wkexpense.action-index',
    layout: 'approval',
    statusFilter: '#query_form select#status',
    statusColors: { ...APPROVAL_COLORS, ps: 'orange', pa: 'teal', pr: 'rose' },
    columns: { col0: 'week', hours: 'value', amount: 'value' },
    card: c => {
      const week = c.text('week');
      const value = splitValue(c.text('value'));
      const start = c.linkParam('startday');
      return {
        meta: [week ? `${c.label('week')} ${week}` : c.text('start_date'),
          c.text('supervisor') && `${c.label('supervisor')}: ${c.text('supervisor')}`],
        amount: withUnit(value.unit, value.number),
        amountTitle: c.label('value'),
        period: dateRange(start, 6),
        chart: barChart({
          values: dailyTotals[`${c.linkParam('user_id')}:${start}`] || [],
          start,
          max: busiestDay,
          format: number => withUnit(value.unit, number),
          label: c.label('value')
        }),
        by: c.text('modified_by'),
        byTitle: c.label('modified_by'),
        actionLabel: c.text('start_date')
      };
    },
    total: rows => sumBy(rows, c => c.text('value'))
  });
})();
