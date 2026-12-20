require_relative 'crm_test_helper'

class CrmContactIssueTest < CrmTestCase
  setup do
    @project = ensure_issue_fixtures
  end

  def issue(subject = 'Crm ticket')
    issue = Issue.new(:project => @project, :tracker => @tracker, :author => @admin, :subject => subject,
                      :status => @issue_status, :priority => @priority)
    save_ignoring_fts(issue)
    issue
  end

  test 'an issue is linked to a contact once' do
    ticket = issue
    link = WkCrmContactIssue.create(:contact_id => @contact.id, :issue_id => ticket.id)
    assert link.persisted?
    duplicate = WkCrmContactIssue.new(:contact_id => @contact.id, :issue_id => ticket.id)
    refute duplicate.valid?
  end

  test 'the contact lists its linked issues' do
    ticket = issue('Linked ticket')
    WkCrmContactIssue.create(:contact_id => @contact.id, :issue_id => ticket.id)
    assert_includes @contact.issues.reload.map(&:id), ticket.id
  end

  test 'a link needs both a contact and an issue' do
    refute WkCrmContactIssue.new(:contact_id => @contact.id).valid?
    refute WkCrmContactIssue.new(:issue_id => issue.id).valid?
  end

  test 'removing a contact removes its issue links' do
    ticket = issue
    WkCrmContactIssue.create(:contact_id => @contact.id, :issue_id => ticket.id)
    assert_difference 'WkCrmContactIssue.count', -1 do
      @contact.destroy
    end
    assert Issue.exists?(ticket.id), 'the issue itself must stay'
  end
end
