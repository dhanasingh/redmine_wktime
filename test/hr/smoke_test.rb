require_relative '../wktime_test_helper'

class WkSmokeTest < WktimeTestCase
  test 'report and import registries load' do
    assert_equal 68, WkHrReport.all.size
    assert_equal 38, WkHrImport.all.size
    assert_equal 0, WkHrImport.all.count { |i| !WkHrImport.supported?(i) }
  end

  test 'report slugs and import slugs are unique' do
    assert_equal WkHrReport.all.size, WkHrReport.all.map(&:slug).uniq.size
    assert_equal WkHrImport.all.size, WkHrImport.all.map(&:slug).uniq.size
  end
end
