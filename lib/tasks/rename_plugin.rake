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

version = ENV['VERSION'].to_i
if ['', 'erpmine'].include?(ENV['NAME'].to_s) && (version.zero? || version >= 20261027000000)
  task 'redmine:plugins:migrate' => 'erpmine:rename_plugin'
end
