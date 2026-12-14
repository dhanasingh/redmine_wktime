(() => {
  const { buildBoard, splitValue, withUnit } = window.WkBoard;

  buildBoard({
    page: '.controller-wkpayroll.action-index',
    layout: 'summary',
    columns: { col0: 'user', col1: 'join_date', col2: 'salary_date', col3: 'basic_pay', col4: 'allowances',
      col5: 'deduction_total', col6: 'reimbursements', col7: 'gross', col8: 'net' },
    card: c => {
      const net = splitValue(c.text('net'));
      return {
        meta: [c.text('join_date') && `${c.label('join_date')}: ${c.text('join_date')}`],
        amount: withUnit(net.unit, net.number),
        amountTitle: c.label('net'),
        period: c.text('salary_date'),
        details: ['basic_pay', 'allowances', 'deduction_total', 'reimbursements', 'gross']
          .map(key => [c.label(key), splitValue(c.text(key)).number.toFixed(2)]),
        actionLabel: c.text('salary_date')
      };
    }
  });
})();
