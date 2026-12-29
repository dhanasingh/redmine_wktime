(() => {
  const { buildBoard } = window.WkBoard;

  buildBoard({
    page: '.controller-wkgltransaction.action-index',
    layout: 'document',
    statusFilter: 'select#trans_type',
    titleKey: 'particulars',
    columns: { trans_type: 'status', col2: 'particulars', col3: 'debit', col4: 'credit' },
    card: c => ({
      amount: c.text('debit') || c.text('credit'),
      amountTitle: c.text('debit') ? c.label('debit') : c.label('credit'),
      period: c.text('trans_date'),
      details: ['debit', 'credit'].map(key => [c.label(key), c.text(key)]),
      actionLabel: c.text('trans_date')
    })
  });
})();
