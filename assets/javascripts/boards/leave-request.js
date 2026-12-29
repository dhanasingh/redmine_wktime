(() => {
  const { buildBoard, dateRange, dayCount, days, APPROVAL_COLORS } = window.WkBoard;
  const leaveDays = c => days(c.text('start_date'), c.text('end_date'));

  buildBoard({
    page: '.controller-wkleaverequest.action-index',
    layout: 'approval',
    statusFilter: 'select#lveStatus',
    statusColors: APPROVAL_COLORS,
    card: c => ({
      meta: [c.text('leave_type')],
      amount: leaveDays(c) ? dayCount(leaveDays(c)) : '',
      period: dateRange(c.text('start_date'), null, c.text('end_date')) || `${c.text('start_date')} – ${c.text('end_date')}`,
      by: c.text('submitted_date') && `${c.label('submitted_date')}: ${c.text('submitted_date')}`,
      actionLabel: c.text('start_date')
    }),
    total: rows => {
      const sum = rows.reduce((total, c) => total + leaveDays(c), 0);
      return sum ? dayCount(sum) : '';
    }
  });
})();
