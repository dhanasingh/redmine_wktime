class AddStatusToWkLeaveReqs < ActiveRecord::Migration[6.1]
  class LeaveReqRecord < ActiveRecord::Base
    self.table_name = 'wk_leave_reqs'
  end

  class StatusRecord < ActiveRecord::Base
    self.table_name = 'wk_statuses'
  end

  def up
    unless column_exists?(:wk_leave_reqs, :status)
      add_column :wk_leave_reqs, :status, :string, limit: 1
      add_index :wk_leave_reqs, :status
    end
    backfill_statuses
  end

  def down
    remove_index :wk_leave_reqs, :status if index_exists?(:wk_leave_reqs, :status)
    remove_column :wk_leave_reqs, :status if column_exists?(:wk_leave_reqs, :status)
  end

  private

  def backfill_statuses
    return unless table_exists?(:wk_statuses)

    LeaveReqRecord.reset_column_information
    LeaveReqRecord.where(status: nil).find_each do |leave_req|
      latest = StatusRecord
               .where(status_for_type: 'WkLeaveReq', status_for_id: leave_req.id)
               .order(status_date: :desc, id: :desc)
               .first
      leave_req.update_column(:status, latest.status) if latest
    end
  end
end
