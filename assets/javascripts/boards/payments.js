(() => {
  const { buildBoard, sumBy } = window.WkBoard;

  buildBoard({
    page: '.controller-wkpayment.action-index, .controller-wksupplierpayment.action-index',
    layout: 'document',
    columns: { payment_type: 'status' },
    card: c => ({
      meta: [c.text('type'), `#${c.text('id')}`],
      amount: c.text('amount'),
      amountTitle: c.label('amount'),
      period: c.text('payment_date'),
      details: c.text('original_amount') !== c.text('amount') ? [[c.label('original_amount'), c.text('original_amount')]] : [],
      actionLabel: c.text('id')
    }),
    total: rows => sumBy(rows, c => c.text('amount'))
  });
})();
