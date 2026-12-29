(() => {
  const { buildBoard, sumBy } = window.WkBoard;

  buildBoard({
    page: '.controller-wkopportunity.action-index',
    layout: 'document',
    statusOrder: $('select#sales_stage option').map((i, o) => o.value).get(),
    titleKey: 'opportunity_name',
    columns: { sales_stage: 'status' },
    card: c => ({
      amount: c.text('amount'),
      amountTitle: c.label('amount'),
      period: c.text('close_date'),
      details: ['parent_type', 'assigned_user_id'].map(key => [c.label(key), c.text(key)]),
      by: c.text('updated_at') && `${c.label('updated_at')}: ${c.text('updated_at')}`
    }),
    total: rows => sumBy(rows, c => c.text('amount'))
  });
})();
