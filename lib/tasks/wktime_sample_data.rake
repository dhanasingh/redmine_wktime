namespace :redmine do
  namespace :wktime do
    desc 'Seed sample ERPmine data (HR user details, currencies)'
    task sample_data: :environment do
      User.active.limit(5).each_with_index do |user, idx|
        eu = user.erpmineuser || WkUser.new(user_id: user.id)
        eu.join_date ||= Date.today - (365 * (idx + 1))
        eu.birth_date ||= Date.new(1990 + idx, (idx % 12) + 1, 15)
        eu.billing_rate ||= 50 + (idx * 15)
        eu.billing_currency ||= '$'
        eu.gender ||= idx.even? ? 'M' : 'F'
        eu.save!
      end
      puts 'ERPmine sample data seeded successfully.'
    end
  end
end
