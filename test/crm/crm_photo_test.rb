require_relative 'crm_test_helper'
require 'tempfile'

class CrmPhotoModelTest < CrmTestCase
  test 'photo_allowed? accepts png, jpeg and gif up to one megabyte' do
    assert WkCrmContact.photo_allowed?('image/png', 1024)
    assert WkCrmContact.photo_allowed?('image/jpeg', 1.megabyte)
    assert WkCrmContact.photo_allowed?('image/gif', 10)
    assert_not WkCrmContact.photo_allowed?('image/png', 0)
    assert_not WkCrmContact.photo_allowed?('image/png', 1.megabyte + 1)
    assert_not WkCrmContact.photo_allowed?('application/pdf', 1024)
  end

  test 'attach_photo stores the image and remove_photo clears it' do
    contact = create_crm_contact('Photo', 'Holder')
    upload = Struct.new(:original_filename, :content_type, :data) do
      def read
        data
      end
    end.new('/tmp/pic.png', 'image/png', "\x89PNG\r\n".b)
    contact.attach_photo(upload)
    assert contact.reload.photo?
    assert_equal 'pic.png', contact.photo_file_name
    assert_equal 'image/png', contact.photo_content_type
    contact.remove_photo
    assert_not contact.reload.photo?
  end
end

class CrmPhotoPagesTest < WktimePagesTestCase
  PNG = "\x89PNG\r\n\x1a\n\x00\x00\x00\rIHDR".b

  setup do
    ensure_builtin_groups
    @reader = sign_in(create_test_user('crm_photo_reader'))
    grant_erp_permission(@reader, 'B_CRM_PRVLG', 'CRM')
    @contact = WkCrmContact.new(:first_name => 'Photo', :last_name => 'Page', :contact_type => 'C',
                                :assigned_user_id => @reader.id)
    @contact.save(:validate => false)
  end

  def upload(content, name, type)
    file = Tempfile.new([File.basename(name, '.*'), File.extname(name)])
    file.binmode
    file.write(content)
    file.rewind
    Rack::Test::UploadedFile.new(file.path, type)
  end

  test 'a photo is uploaded and served back' do
    post '/wkcrmphotos', :params => { :contact_id => @contact.id, :photo => upload(PNG, 'face.png', 'image/png') }
    assert_response :redirect
    assert @contact.reload.photo?
    get "/wkcrmphotos/#{@contact.id}"
    assert_response :success
    assert_equal 'image/png', response.content_type
    assert_equal PNG, response.body.b
  end

  test 'a non image upload is refused' do
    assert_no_difference 'WkCrmContact.where.not(:photo_data => nil).count' do
      post '/wkcrmphotos', :params => { :contact_id => @contact.id, :photo => upload('plain', 'notes.txt', 'text/plain') }
    end
    assert_response :redirect
    assert_not @contact.reload.photo?
  end

  test 'an upload without a file is refused' do
    post '/wkcrmphotos', :params => { :contact_id => @contact.id }
    assert_response :redirect
    assert_not @contact.reload.photo?
  end

  test 'the photo is removed' do
    post '/wkcrmphotos', :params => { :contact_id => @contact.id, :photo => upload(PNG, 'face.png', 'image/png') }
    assert @contact.reload.photo?
    delete "/wkcrmphotos/#{@contact.id}"
    assert_response :redirect
    assert_not @contact.reload.photo?
  end

  test 'a contact without a photo has nothing to serve' do
    get "/wkcrmphotos/#{@contact.id}"
    assert_response :not_found
  end

  test 'a user without a CRM permission cannot upload or read a photo' do
    post '/wkcrmphotos', :params => { :contact_id => @contact.id, :photo => upload(PNG, 'face.png', 'image/png') }
    assert @contact.reload.photo?
    sign_in(create_test_user('crm_photo_outsider'))
    get "/wkcrmphotos/#{@contact.id}"
    assert_response :forbidden
    post '/wkcrmphotos', :params => { :contact_id => @contact.id, :photo => upload(PNG, 'face.png', 'image/png') }
    assert_response :forbidden
  end

  test 'the contact page renders the photo panel and the contact list a thumbnail' do
    post '/wkcrmphotos', :params => { :contact_id => @contact.id, :photo => upload(PNG, 'face.png', 'image/png') }
    get '/wkcrmcontact/edit', :params => { :contact_id => @contact.id }
    assert_response :success
    assert_includes response.body, 'crm-photo'
    get '/wkcrmcontact'
    assert_response :success
    assert_includes response.body, 'wk-crm-thumb'
  end
end
