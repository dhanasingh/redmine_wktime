(() => {
  const { buildBoard } = window.WkBoard;

  buildBoard({
    page: '.controller-wksurvey.action-index, .controller-wksurvey.action-user_survey, .controller-rmevaluation.action-index',
    layout: 'record',
    statusFilter: 'select#status',
    statusOrder: ['N', 'O', 'C', 'A'],
    statusColors: { n: 'blue', o: 'green', c: 'amber', a: 'slate' },
    titleKey: 'survey',
    columns: { col3: 'points' },
    card: c => ({
      details: [[c.label('points'), c.text('points')]]
    })
  });
})();
