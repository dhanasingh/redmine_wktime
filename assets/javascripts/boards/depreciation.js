(() => {
  const { buildBoard } = window.WkBoard;

  buildBoard({
    page: '.controller-wkassetdepreciation.action-index',
    layout: 'document',
    titleKey: 'asset_name',
    columns: { col3: 'purchase_value', col7: 'current_value' },
    card: c => ({
      meta: [c.text('product_name')],
      amount: c.text('current_value'),
      amountTitle: c.label('current_value'),
      period: c.text('depreciation_date'),
      details: ['purchase_date', 'purchase_value', 'previous_value', 'depreciation'].map(key => [c.label(key), c.text(key)])
    })
  });
})();
