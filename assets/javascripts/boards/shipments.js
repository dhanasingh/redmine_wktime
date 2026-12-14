(() => {
  const { buildBoard } = window.WkBoard;
  const delivery = $('body').is('.controller-wkdelivery');

  buildBoard({
    page: '.controller-wkshipment.action-index, .controller-wkdelivery.action-index',
    layout: 'document',
    titleKey: 'shipment_name',
    columns: delivery ? { col3: 'delivery_status', col4: 'amount' } : { col3: 'amount' },
    card: c => ({
      meta: [c.text('serial_number'), c.text('delivery_status')],
      amount: c.text('amount'),
      amountTitle: c.label('amount'),
      period: c.text('shipment_date'),
      actionLabel: c.text('serial_number')
    })
  });
})();
