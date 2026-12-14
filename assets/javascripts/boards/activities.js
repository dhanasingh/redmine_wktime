(() => {
  const { buildBoard } = window.WkBoard;
  const minutes = text => text.replace(/:\d{2}$/, '');

  buildBoard({
    page: '.controller-wkcrmactivity.action-index',
    layout: 'record',
    statusFilter: 'select#status',
    statusColors: { ns: 'blue', ip: 'amber', pi: 'violet', d: 'slate', c: 'green' },
    titleKey: 'subject_name',
    card: c => ({
      meta: [c.text('activity_type'), c.text('parent_type')],
      details: ['start_date', 'end_date'].map(key => [c.label(key), minutes(c.text(key))]),
      by: c.text('assigned_user_id'),
      byTitle: c.label('assigned_user_id')
    })
  });
})();
