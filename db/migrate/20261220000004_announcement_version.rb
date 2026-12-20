class AnnouncementVersion < ActiveRecord::Migration[5.2]
  def up
    add_column :wk_announcements, :version, :integer, :default => 1, :null => false unless column_exists?(:wk_announcements, :version)
  end

  def down
    remove_column :wk_announcements, :version if column_exists?(:wk_announcements, :version)
  end
end
