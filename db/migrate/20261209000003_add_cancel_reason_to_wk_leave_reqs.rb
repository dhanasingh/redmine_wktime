class AddCancelReasonToWkLeaveReqs < ActiveRecord::Migration[6.1]
  def change
    unless column_exists?(:wk_leave_reqs, :cancel_reason)
      add_column :wk_leave_reqs, :cancel_reason, :text
    end
  end
end
