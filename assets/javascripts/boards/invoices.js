(() => {
  const { buildBoard, sumBy } = window.WkBoard;

  buildBoard({
    page: ['wkinvoice', 'wkquote', 'wkpurchaseorder', 'wksupplierinvoice', 'wksalesquote'].map(name => `.controller-${name}.action-index`).join(', '),
    layout: 'document',
    statusColors: { o: 'blue', c: 'green' },
    columns: { col2: 'project' },
    card: c => ({
      meta: [c.text('invoice_number') && `#${c.text('invoice_number')}`, c.text('project')],
      amount: c.text('amount'),
      amountTitle: c.label('amount'),
      period: c.text('invoice_date'),
      details: ['start_date', 'end_date', 'quantity'].map(key => [c.label(key), c.text(key)]),
      by: c.text('modified'),
      byTitle: c.label('modified'),
      actionLabel: c.text('invoice_number')
    }),
    total: rows => sumBy(rows, c => c.text('amount'))
  });
})();
