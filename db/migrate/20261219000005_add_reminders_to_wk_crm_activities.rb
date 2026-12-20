class AddRemindersToWkCrmActivities < ActiveRecord::Migration[5.2]
  def change
    add_column :wk_crm_activities, :reminder_on, :date
    add_column :wk_crm_activities, :reminder_done, :boolean, :default => false, :null => false
    add_index :wk_crm_activities, [:reminder_done, :reminder_on], :name => 'index_wk_crm_activities_on_reminder'
  end
end
