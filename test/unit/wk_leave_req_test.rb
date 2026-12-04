require File.expand_path('../../test_helper', __FILE__)

class WkLeaveReqTest < ActiveSupport::TestCase

  def test_truth
    assert true
  end

  def test_has_status_column
    assert_includes WkLeaveReq.column_names, 'status'
  end
end
