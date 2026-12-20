require_relative 'crm_test_helper'
require 'tempfile'

class CrmImportPagesTest < WktimePagesTestCase
  setup do
    ensure_builtin_groups
    @reader = sign_in(create_test_user('crm_imp_reader'))
    grant_erp_permission(@reader, 'B_CRM_PRVLG', 'CRM')
    @uploads = []
  end

  teardown do
    @uploads.each { |file| file.close! if File.exist?(file.path) }
  end

  def upload(text, name)
    file = Tempfile.new([File.basename(name, '.*'), File.extname(name)])
    file.write(text)
    file.rewind
    @uploads << file
    Rack::Test::UploadedFile.new(file.path, 'text/plain')
  end

  def post_import(text, name, kind, format)
    post '/wkcrmimport', :params => { :kind => kind, :import_format => format, :import_file => upload(text, name) }
  end

  test 'a CSV of contacts creates the contacts and their address' do
    csv = "first_name,last_name,email,phone\nAsha,Rao,asha@example.com,555-0100\n"
    assert_difference 'WkCrmContact.count', 1 do
      post_import(csv, 'contacts.csv', 'contact', 'csv')
    end
    assert_response :redirect
    contact = WkCrmContact.order(:id).last
    assert_equal 'Asha', contact.first_name
    assert_equal 'Rao', contact.last_name
    address = WkAddress.find(contact.address_id)
    assert_equal 'asha@example.com', address.email
    assert_equal '555-0100', address.work_phone
  end

  test 'a quoted CSV field keeps its comma and doubled quotes' do
    csv = "first_name,last_name,title\nBo,\"Rao, Jr\",\"Sales \"\"Lead\"\"\"\n"
    assert_difference 'WkCrmContact.count', 1 do
      post_import(csv, 'quoted.csv', 'contact', 'csv')
    end
    contact = WkCrmContact.order(:id).last
    assert_equal 'Rao, Jr', contact.last_name
    assert_equal 'Sales "Lead"', contact.title
  end

  test 'a CSV row without a last name is skipped' do
    csv = "first_name,last_name\nAsha,Rao\nOnlyFirst,\n"
    assert_difference 'WkCrmContact.count', 1 do
      post_import(csv, 'skipped.csv', 'contact', 'csv')
    end
  end

  test 'a CSV of accounts creates the account and skips the duplicate name' do
    csv = "name,industry,email\nAcme Ltd,Retail,info@acme.example\n\nacme ltd,Retail,\n"
    assert_difference 'WkAccount.count', 1 do
      post_import(csv, 'accounts.csv', 'account', 'csv')
    end
  end

  test 'a vCard file creates a contact' do
    vcard = "BEGIN:VCARD\nVERSION:3.0\nN:Menon;Deepa;;;\nFN:Deepa Menon\nEMAIL:deepa@example.com\nTEL:555-0199\nORG:Acme Ltd\nEND:VCARD\n"
    assert_difference 'WkCrmContact.count', 1 do
      post_import(vcard, 'contacts.vcf', 'contact', 'vcard')
    end
    contact = WkCrmContact.order(:id).last
    assert_equal 'Deepa', contact.first_name
    assert_equal 'Menon', contact.last_name
    assert_equal 'deepa@example.com', WkAddress.find(contact.address_id).email
  end

  test 'an import without a file is refused' do
    assert_no_difference 'WkCrmContact.count' do
      post '/wkcrmimport', :params => { :kind => 'contact', :import_format => 'csv' }
    end
    assert_response :redirect
  end

  test 'the import page renders the upload form' do
    get '/wkcrmimport'
    assert_response :success
    assert_includes response.body, 'import_file'
    assert_includes response.body, 'kind'
  end

  test 'a user without a CRM permission cannot import' do
    sign_in(create_test_user('crm_imp_outsider'))
    get '/wkcrmimport'
    assert_response :forbidden
    post '/wkcrmimport', :params => { :kind => 'account', :import_format => 'csv' }
    assert_response :forbidden
  end
end
