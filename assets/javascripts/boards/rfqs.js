(() => {
  const { buildBoard, dateRange } = window.WkBoard;

  buildBoard({
    page: '.controller-wkrfq.action-index',
    layout: 'record',
    statusColors: { o: 'blue', c: 'green' },
    columns: { col0: 'id' },
    card: c => ({
      meta: [`#${c.text('id')}`, dateRange(c.text('start_date'), null, c.text('end_date'))],
      details: ['start_date', 'end_date'].map(key => [c.label(key), c.text(key)])
    })
  });
})();
