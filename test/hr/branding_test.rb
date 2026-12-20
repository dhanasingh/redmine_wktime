require_relative '../wktime_test_helper'

class BrandingTest < WktimePagesTestCase
  setup do
    ensure_builtin_groups
    @admin = sign_in(create_test_user('brand_admin', true))
    grant_erp_permission(@admin, 'A_EMP')
  end

  test 'the branding page renders the scraped form' do
    get '/wkbranding'
    assert_response :success
    assert_includes response.body, 'Branding'
    assert_includes response.body, 'Upload logo'
    assert_includes response.body, 'name="logo"'
  end

  test 'a png logo is stored and served' do
    upload = Rack::Test::UploadedFile.new(StringIO.new("\x89PNG\r\n\x1a\n".b), 'image/png', original_filename: 'logo.png')
    post '/wkbranding/save', :params => { :logo => upload }
    assert_response :redirect
    get '/wkbranding'
    assert_includes response.body, 'logo.png'
    assert_includes response.body, 'Remove the logo'
    get '/wkbranding/logo'
    assert_response :success
    assert_equal 'image/png', response.media_type
  end

  test 'a non image logo is refused' do
    upload = Rack::Test::UploadedFile.new(StringIO.new('hello'), 'text/plain', original_filename: 'notes.txt')
    post '/wkbranding/save', :params => { :logo => upload }
    assert_response :redirect
    get '/wkbranding'
    assert_not_includes response.body, 'notes.txt'
  end

  test 'a plain user cannot open branding' do
    user = sign_in(create_test_user('brand_plain', false))
    user.instance_variable_set(:@wktime_erp_permissions, nil)
    get '/wkbranding'
    assert_response :forbidden
  end
end
