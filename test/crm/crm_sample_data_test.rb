require_relative 'crm_test_helper'
require 'rake'
load File.expand_path('../../lib/tasks/wktime_sample_data.rake', __dir__)

class CrmSampleDataTest < WktimeTestCase
  def counts
    { :accounts => WkAccount.count, :contacts => WkCrmContact.count, :leads => WkLead.count,
      :opportunities => WkOpportunity.count, :activities => WkCrmActivity.count, :notes => WkCrmNote.count,
      :tags => WkCrmTag.count, :taggings => WkCrmTagging.count, :queries => WkCrmQuery.count,
      :recent_views => WkCrmRecentView.count }
  end

  test 'the sample data task seeds CRM records and is idempotent' do
    before = counts
    capture_io { WktimeSampleData.run }
    after_first = counts
    assert_operator after_first[:accounts], :>, before[:accounts]
    assert_operator after_first[:contacts], :>, before[:contacts]
    assert_operator after_first[:leads], :>, before[:leads]
    assert_operator after_first[:opportunities], :>, before[:opportunities]
    assert_operator after_first[:activities], :>, before[:activities]
    assert_operator after_first[:notes], :>, before[:notes]
    assert_operator after_first[:queries], :>, before[:queries]
    assert_operator after_first[:taggings], :>, before[:taggings]

    capture_io { WktimeSampleData.run }
    assert_equal after_first, counts
  end

  test 'the seeded accounts contain a duplicate pair and the activities a due reminder' do
    capture_io { WktimeSampleData.run }
    group = WkAccount.duplicate_groups.find { |rows| rows.map(&:name).uniq == ['Acme Industries'] }
    assert_not_nil group
    assert_equal 2, group.size

    activity = WkCrmActivity.find_by(:name => 'Discovery call with Acme')
    assert_not_nil activity
    assert_equal Date.today - 1, activity.reminder_on
    assert activity.reminder_due?
  end
end
