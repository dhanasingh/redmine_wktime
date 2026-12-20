require_relative 'crm_test_helper'

class CrmNotesTest < CrmTestCase
  test 'a note is stored against the lead and listed newest first' do
    lead = create_crm_lead
    WkCrmNote.create!(:noteable_type => 'WkLead', :noteable_id => lead.id, :user_id => @admin.id, :note => 'first note')
    WkCrmNote.create!(:noteable_type => 'WkLead', :noteable_id => lead.id, :user_id => @admin.id, :note => 'second note')

    notes = lead.crm_notes.recent.to_a
    assert_equal 2, notes.size
    assert_equal 'second note', notes.first.note
  end

  test 'a note needs a body and a known record type' do
    lead = create_crm_lead
    blank = WkCrmNote.new(:noteable_type => 'WkLead', :noteable_id => lead.id, :user_id => @admin.id, :note => '')
    refute blank.valid?
    unknown = WkCrmNote.new(:noteable_type => 'TimeEntry', :noteable_id => 1, :user_id => @admin.id, :note => 'x')
    refute unknown.valid?
  end

  test 'a private note is hidden from other users but visible to its author and to a CRM administrator' do
    lead = create_crm_lead
    author = create_test_user('crm_note_author')
    other = create_test_user('crm_note_other')
    grant_crm_permission(author, 'B_CRM_PRVLG')
    grant_crm_permission(other, 'B_CRM_PRVLG')
    grant_crm_permission(@admin, 'A_CRM_PRVLG')
    WkCrmNote.create!(:noteable_type => 'WkLead', :noteable_id => lead.id, :user_id => author.id,
                      :note => 'secret', :is_private => true)

    assert_equal ['secret'], WkCrmNote.visible_to(author, false).map(&:note)
    assert_empty WkCrmNote.visible_to(other, false)
    assert_equal ['secret'], WkCrmNote.visible_to(other, true).map(&:note)
  end

  test 'a public note is visible to every CRM reader' do
    lead = create_crm_lead
    other = create_test_user('crm_note_reader')
    WkCrmNote.create!(:noteable_type => 'WkLead', :noteable_id => lead.id, :user_id => @admin.id, :note => 'open')
    assert_equal ['open'], WkCrmNote.visible_to(other, false).map(&:note)
  end

  test 'notes hang off every CRM record type' do
    lead = create_crm_lead
    account = create_crm_account('Note Account')
    opportunity = create_crm_opportunity('Note Deal', account)
    [@contact, account, lead, opportunity].each do |record|
      note = WkCrmNote.create!(:noteable_type => record.class.name, :noteable_id => record.id,
                               :user_id => @admin.id, :note => "note on #{record.class.name}")
      assert_includes record.crm_notes.reload.map(&:id), note.id
    end
  end

  test 'deleting a record removes its notes' do
    account = create_crm_account('Note Delete Account')
    WkCrmNote.create!(:noteable_type => 'WkAccount', :noteable_id => account.id, :user_id => @admin.id, :note => 'gone')
    assert_difference 'WkCrmNote.count', -1 do
      account.destroy
    end
  end
end
