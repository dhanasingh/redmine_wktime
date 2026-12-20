namespace :redmine do
  namespace :wktime do
    desc 'Generate leave ledger entitlement entries and wk_user_leaves balances from leave policies. YEAR=2026 by default.'
    task :generate_leave_accruals => :environment do
      year = (ENV['YEAR'].presence || Date.current.year).to_i
      result = WkLeaveAccrualGenerator.new(year).run
      puts "Leave accruals for #{year}: ledger entries created=#{result[:ledger_entries]} balances updated=#{result[:balances]}"
    end
  end
end
