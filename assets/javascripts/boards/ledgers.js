(() => {
  const { buildBoard } = window.WkBoard;

  buildBoard({
    page: '.controller-wkledger.action-index',
    layout: 'record',
    card: c => ({
      meta: [c.text('type')]
    })
  });
})();
