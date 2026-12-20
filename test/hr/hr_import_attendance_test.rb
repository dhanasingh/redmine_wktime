require_relative '../wktime_test_helper'

# The attendance import page behind /wkmyattendance/import: upload a CSV, preview
# the rows, confirm, and the punches are stored.
class HrAttendanceImportTest < WktimePagesTestCase
  setup do
    ensure_builtin_groups
    @admin = sign_in(create_test_user('attimport_admin', true))
    grant_erp_permission(@admin, 'A_EMP')
    @employee = create_test_user('attimport_emp', false, 'E-IMP-1')
  end

  def upload(body)
    file = Tempfile.new(['attendance', '.csv'])
    file.write(body)
    file.rewind
    post '/wkmyattendance/import', :params => { :file => Rack::Test::UploadedFile.new(file.path, 'text/csv') }
    file.close
  end

  def token_from(body)
    marker = 'name="token"'
    start = body.index(marker)
    return nil if start.nil?
    value_start = body.index('value="', start)
    return nil if value_start.nil?
    value_start += 7
    body[value_start...body.index('"', value_start)]
  end

  test 'the import page renders the upload form' do
    get '/wkmyattendance/import'
    assert_response :success
    assert_includes response.body, 'att_file'
    assert_includes response.body, 'csv'
  end

  test 'an uploaded attendance csv is previewed and stored on confirm' do
    upload("employee_number,date,clock_in,clock_out\nE-IMP-1,2026-12-01,09:00,18:00\n")
    assert_response :success
    assert_includes response.body, 'E-IMP-1'
    token = token_from(response.body)
    assert_not_nil token

    post '/wkhrimport/attendance/confirm', :params => { :token => token }
    assert_response :success
    punches = WkAttendance.where(:user_id => @employee.id)
    assert_equal 1, punches.count
    assert_equal 9.0, punches.first.hours.to_f
  end

  test 'a csv with a missing column is refused' do
    upload("employee_number,date\nE-IMP-1,2026-12-01\n")
    assert_response :redirect
    assert_equal 0, WkAttendance.where(:user_id => @employee.id).count
  end

  test 'a plain user cannot open the import page' do
    plain = sign_in(create_test_user('attimport_plain', false))
    plain.instance_variable_set(:@wktime_erp_permissions, nil)
    get '/wkmyattendance/import'
    assert_response :forbidden
  end
end
