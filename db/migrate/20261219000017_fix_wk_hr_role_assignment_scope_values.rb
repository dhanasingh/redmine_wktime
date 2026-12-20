class FixWkHrRoleAssignmentScopeValues < ActiveRecord::Migration[5.2]
  def up
    # The scraped grant form offers all / department / location, with "all"
    # labelled "Whole organization"; the earlier rows used "organization".
    execute("UPDATE wk_hr_role_assignments SET scope = 'all' WHERE scope = 'organization'")
    execute("UPDATE wk_hr_role_assignments SET scope = 'department' WHERE scope = 'self'")
    change_column_default :wk_hr_role_assignments, :scope, 'all'
  end

  def down
    change_column_default :wk_hr_role_assignments, :scope, 'organization'
    execute("UPDATE wk_hr_role_assignments SET scope = 'organization' WHERE scope = 'all'")
  end
end
