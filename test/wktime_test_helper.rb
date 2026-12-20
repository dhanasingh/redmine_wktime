# Self-contained test helper for the HR rebuild tests. It boots the Rails test
# environment without Redmine's test_helper, which requires mocha (not
# installed: the bundle is configured with BUNDLE_WITHOUT=test).
require File.expand_path('../../../config/environment', __dir__)
require 'rails/test_help'

module WktimeFixtures
  # Users are created without the password/mail validations so the tests do not
  # depend on Redmine's account rules.
  def create_test_user(login, admin = false, employee_number = nil)
    user = User.new(:login => login, :firstname => login.capitalize, :lastname => 'Tester',
                    :mail => "#{login}@example.com", :status => User::STATUS_ACTIVE,
                    :language => Setting.default_language, :admin => admin)
    user.save(:validate => false)
    wk = WkUser.find_or_initialize_by(:user_id => user.id)
    wk.employee_id = employee_number if employee_number.present?
    wk.save(:validate => false)
    user
  end

  def create_enum(type, name)
    WkCrmEnumeration.find_or_create_by(:enum_type => type, :name => name) { |e| e.active = true; e.position = 1 }
  end

  # The full text search plugin reacts to project/issue commits and needs
  # pgroonga, which the test schema does not have; the row is written before the
  # hook fails, so the failure is swallowed here.
  def save_ignoring_fts(record)
    record.save(:validate => false)
  rescue StandardError => e
    Rails.logger.warn "Fixture save raised (#{record.class}): #{e.class}: #{e.message}"
    record.id.present?
  end

  # Minimal Redmine rows an issue-backed leave type needs.
  def ensure_issue_fixtures
    @issue_status ||= IssueStatus.where(:name => 'New').first ||
                      IssueStatus.new(:name => 'New', :is_closed => false).tap { |s| save_ignoring_fts(s) }
    @priority ||= IssuePriority.where(:name => 'Normal').first ||
                  IssuePriority.new(:name => 'Normal').tap { |p| save_ignoring_fts(p) }
    @tracker ||= Tracker.where(:name => 'HR').first ||
                 Tracker.new(:name => 'HR', :is_in_roadmap => false, :private_by_default => false).tap { |t| save_ignoring_fts(t) }
    @project ||= Project.where(:identifier => 'hr-test-project').first ||
                 Project.new(:name => 'HR test project', :identifier => 'hr-test-project', :is_public => true,
                             :tracker_ids => [@tracker.id]).tap { |p| save_ignoring_fts(p) }
    @project
  end

  def create_leave_type_issue(name, paid = true)
    ensure_issue_fixtures
    issue = Issue.new(:project => @project, :tracker => @tracker, :author => @admin, :subject => name,
                      :status => @issue_status, :priority => @priority)
    save_ignoring_fts(issue)
    WkLeaveTypeSetting.find_or_create_by(:issue_id => issue.id) do |s|
      s.code = name.upcase.gsub(' ', '_')
      s.status = 'active'
      s.is_paid = paid
    end
    issue
  end

  def create_approved_leave(user, issue, from, to)
    request = WkLeaveReq.new(:user_id => user.id, :leave_type_id => issue.id, :start_date => from, :end_date => to)
    request.save(:validate => false)
    request.wkstatus.create!(:status_for_type => 'WkLeaveReq', :status => 'A',
                             :status_date => Time.current, :status_by_id => @admin.id)
    request
  end

  def workforce_settings(values)
    setting = WkSetting.where(:name => 'wktime_workforce_settings').first ||
              WkSetting.new(:name => 'wktime_workforce_settings')
    setting.value = values.to_json
    setting.save
  end

  # Redmine inserts the two builtin groups in a migration; the test database is
  # loaded from db/schema.rb, which carries structure only, so any test that
  # signs in a non-admin user has to create them first.
  def ensure_builtin_groups
    unless GroupAnonymous.any?
      anonymous = GroupAnonymous.new(:lastname => 'Anonymous users')
      anonymous.status = 1
      anonymous.save(:validate => false)
    end
    unless GroupNonMember.any?
      non_member = GroupNonMember.new(:lastname => 'Non member users')
      non_member.status = 1
      non_member.save(:validate => false)
    end
  end

  # ERPmine permissions come from group membership, so the user is put into a
  # group that carries the given privilege.
  def grant_erp_permission(user, short_name = 'A_EMP', modules = 'HR')
    permission = WkPermission.find_or_initialize_by(:short_name => short_name)
    if permission.new_record?
      permission.name = short_name
      permission.modules = modules
      permission.save!
    end
    group = Group.find_or_initialize_by(:lastname => "WkTime Test #{short_name}")
    if group.new_record?
      group.firstname = 'WK'
      group.type = 'Group'
      group.save!
    end
    group.users << user unless group.users.include?(user)
    WkGroupPermission.find_or_create_by(:group_id => group.id, :permission_id => permission.id)
    user
  end
end

class WktimeTestCase < ActiveSupport::TestCase
  include WktimeFixtures

  setup do
    @previous_user = User.current
    @admin = User.find_by(:login => 'wkt_admin') || create_test_user('wkt_admin', true)
    User.current = @admin
  end

  teardown do
    User.current = @previous_user
  end
end

# Page level (integration) tests. Redmine's own functional tests depend on mocha
# which is not installed in this bundle, so pages are driven through the login
# form and the ERP permission rows are created here instead.
class WktimePagesTestCase < ActionDispatch::IntegrationTest
  include WktimeFixtures

  LOGIN_PASSWORD = 'wktime_test_pw'.freeze

  def sign_in(user)
    ensure_builtin_groups
    user.password = LOGIN_PASSWORD
    user.password_confirmation = LOGIN_PASSWORD
    user.status = User::STATUS_ACTIVE
    user.save(:validate => false)
    post '/login', :params => { :username => user.login, :password => LOGIN_PASSWORD }
    assert_response :redirect, "login failed for #{user.login}"
    user
  end

end
