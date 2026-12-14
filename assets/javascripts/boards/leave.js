(() => {
  const { buildBoard } = window.WkBoard;

  buildBoard({
    page: '.controller-wkattendance.action-index',
    layout: 'summary',
    card: c => ({
      muted: $(c.row).hasClass('locked'),
      details: c.columns.filter(col => /^col\d+$/.test(col.key))
        .map(col => [col.label, c.text(col.key) || '0', !c.text(col.key)])
    })
  });
})();
