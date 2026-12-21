class AnnouncementAckVersion < ActiveRecord::Migration[5.2]
  def up
    unless column_exists?(:wk_announcement_acknowledgements, :version)
      add_column :wk_announcement_acknowledgements, :version, :integer, :default => 1, :null => false
    end
  end

  def down
    remove_column :wk_announcement_acknowledgements, :version if column_exists?(:wk_announcement_acknowledgements, :version)
  end
end
