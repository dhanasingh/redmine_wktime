(() => {
  const { buildBoard } = window.WkBoard;

  buildBoard({
    page: '.controller-wkskill.action-index',
    layout: 'summary',
    titleKey: 'skill_set',
    card: c => {
      const forProject = c.columns[0].key !== 'user';
      return {
        meta: [forProject ? '' : c.text('user')],
        details: ['rating', 'interest_level', 'experience', 'last_used'].map(key => [c.label(key), c.text(key)]),
        by: forProject ? c.text('user') : '',
        byTitle: forProject ? c.label('user') : ''
      };
    }
  });
})();
