namespace :redmine do
  namespace :wktime do
    desc 'Publish scheduled announcements whose publish_at has passed and expire announcements whose expires_at has passed.'
    task :publish_announcements => :environment do
      now = Time.current
      published = WkAnnouncement.where(:status => 'scheduled').where('publish_at IS NOT NULL AND publish_at <= ?', now)
      count = published.update_all(:status => 'published')
      expired = WkAnnouncement.where(:status => 'published').where('expires_at IS NOT NULL AND expires_at <= ?', now)
      expired_count = expired.update_all(:status => 'expired')
      puts "Announcements: published=#{count} expired=#{expired_count}"
    end
  end
end
