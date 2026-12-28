namespace :erpmine do
  desc 'Move redmine_wktime migration and settings rows to erpmine'
  task rename_plugin: :environment do
    conn = ActiveRecord::Base.connection
    conn.transaction do
      conn.execute("UPDATE schema_migrations SET version = REPLACE(version, '-redmine_wktime', '-erpmine') WHERE version LIKE '%-redmine_wktime'")
      conn.execute("UPDATE settings SET name = 'plugin_erpmine' WHERE name = 'plugin_redmine_wktime'")
    end
    Setting.clear_cache
  end
end

if ['', 'erpmine'].include?(ENV['NAME'].to_s) && ENV['VERSION'].to_i.zero?
  task 'redmine:plugins:migrate' => 'erpmine:rename_plugin'
end
