require_relative '../wktime_test_helper'

# Every page the HR sidebar links to must answer: no 404s, no 500s. The hrefs
# are read out of the rendered sidebar so the test follows the navigation the
# user actually sees.
class HrNavPagesTest < WktimePagesTestCase
  setup do
    ensure_builtin_groups
    @admin = sign_in(create_test_user('nav_admin', true))
    []
  end

  def sidebar_hrefs(body)
    start = body.index('id="rhr-nav"')
    return [] if start.nil?
    finish = body.index('</nav>', start) || body.length
    segment = body[start...finish]
    hrefs = []
    marker = 'href="'
    index = 0
    while (found = segment.index(marker, index))
      from = found + marker.length
      to = segment.index('"', from)
      hrefs << segment[from...to]
      index = to + 1
    end
    hrefs
  end

  test 'every HR sidebar link answers for an HR administrator' do
    %w[A_EMP A_ATTEND V_REPORT A_PAYRL ADM_ERP B_CRM_PRVLG A_CRM_PRVLG].each do |perm|
      grant_erp_permission(@admin, perm)
    end
    get '/wkaccess'
    assert_response :success
    hrefs = sidebar_hrefs(response.body)
    assert_operator hrefs.size, :>=, 30
    failures = []
    hrefs.uniq.each do |href|
      next unless href.start_with?('/')
      get href
      next if [200, 302, 403].include?(response.status)
      failures << "#{href} -> #{response.status}"
    end
    assert_equal [], failures
  end
end
