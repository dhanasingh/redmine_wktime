class AddResourcePlannerPermission < ActiveRecord::Migration[5.2]
  def up
    return if WkPermission.exists?(:short_name => 'A_PLANNER')

    # The existing rows were inserted with explicit ids, so the id sequence is
    # behind the table and would hand out a duplicate key.
    next_id = (WkPermission.maximum(:id) || 0) + 1
    WkPermission.create(:id => next_id, :name => 'ADMIN RESOURCE PLANNER PRIVILEGE',
                        :short_name => 'A_PLANNER', :modules => 'HR')
    resync_permission_sequence
  end

  def down
    ids = WkPermission.where(:short_name => 'A_PLANNER').pluck(:id)
    WkGroupPermission.where(:permission_id => ids).delete_all if ids.any?
    WkPermission.where(:short_name => 'A_PLANNER').delete_all
  end

  private

  def resync_permission_sequence
    return unless ActiveRecord::Base.connection.adapter_name == 'PostgreSQL'
    ActiveRecord::Base.connection.execute(
      "SELECT setval(pg_get_serial_sequence('wk_permissions', 'id'), " \
      "COALESCE((SELECT MAX(id) FROM wk_permissions), 1), true)"
    )
  end
end
