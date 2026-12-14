(() => {
  const { buildBoard, isChecked } = window.WkBoard;

  buildBoard({
    page: '.controller-wkproductitem.action-index',
    layout: 'summary',
    titleKey: 'product_name',
    card: c => ({
      meta: [[c.text('brand_name'), c.text('product_model_name')].filter(Boolean).join(' · ')],
      amount: [c.text('available_quantity'), c.text('uom_short_desc')].filter(Boolean).join(' '),
      amountTitle: c.label('available_quantity'),
      period: `${c.label('total_quantity')}: ${c.text('total_quantity')}`,
      details: [[c.label('selling_price'), [c.text('currency'), c.text('selling_price')].filter(Boolean).join(' ')],
        ...['serial_number', 'location_name', 'project_name', 'product_attribute_name'].map(key => [c.label(key), c.text(key)])]
    })
  });

  buildBoard({
    page: '.controller-wkasset.action-index, .controller-rmapartment.action-index',
    layout: 'record',
    titleKey: 'parent_name',
    card: c => ({
      meta: [c.text('product_name'), c.text('asset_name')],
      details: ['rate', 'serial_number', 'owner_type', 'location_name', 'project_name'].map(key => [c.label(key), c.text(key)]),
      by: isChecked(c.cells.is_loggable) ? c.label('is_loggable') : ''
    })
  });
})();
