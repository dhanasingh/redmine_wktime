(() => {
  const { buildBoard } = window.WkBoard;

  buildBoard({
    page: '.controller-wkproduct.action-index',
    layout: 'record',
    titleKey: 'product_name',
    card: c => ({
      meta: [c.text('category')],
      details: [[c.label('uom'), c.text('uom')]]
    })
  });
})();
