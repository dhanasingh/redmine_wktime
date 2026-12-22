class LeaveTypeColourBands < ActiveRecord::Migration[7.0]
  # The leave type colour column spoke purple and grey while the rhr bands are
  # named violet and slate (see assets/stylesheets/rhr/rhr_leave.css), so a
  # stored colour could not be drawn. Rename the stored values to the band
  # names the stylesheet defines.
  RENAMES = { 'purple' => 'violet', 'grey' => 'slate' }.freeze

  def up
    return unless table_exists?(:wk_leave_type_settings)
    RENAMES.each do |from, to|
      execute("UPDATE wk_leave_type_settings SET color = '#{to}' WHERE color = '#{from}'")
    end
  end

  def down
    return unless table_exists?(:wk_leave_type_settings)
    RENAMES.each do |from, to|
      execute("UPDATE wk_leave_type_settings SET color = '#{from}' WHERE color = '#{to}'")
    end
  end
end
