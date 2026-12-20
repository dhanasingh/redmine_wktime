namespace :wktime do
  namespace :patches do
    desc 'Verifies that the ERPmine core patches are applied to the Redmine classes'
    task :check => :environment do
      root = File.expand_path('../../..', __FILE__)
      results = []

      Dir[File.join(root, 'lib', 'send_patch', '*.rb')].sort.each do |file|
        base = File.basename(file, '.rb')
        klass_name = base.camelize.sub('Patch', '')
        module_name = "SendPatch::#{base.camelize}"
        begin
          klass = klass_name.constantize
          mod = module_name.constantize
          if klass.ancestors.include?(mod)
            results << [base, 'OK', '']
          else
            results << [base, 'NOT APPLIED', "#{module_name} is not included in #{klass_name}"]
          end
        rescue StandardError => e
          results << [base, 'FAILED', "#{e.class}: #{e.message}"]
        end
      end

      Dir[File.join(root, 'lib', 'load_patch', '*.rb')].sort.each do |file|
        base = File.basename(file, '.rb')
        begin
          require_dependency file
          results << [base, 'OK', '']
        rescue StandardError => e
          results << [base, 'FAILED', "#{e.class}: #{e.message}"]
        end
      end

      width = results.map { |row| row[0].size }.max.to_i
      results.each { |name, status, note| puts format("%-#{width}s  %-12s %s", name, status, note) }
      failed = results.reject { |_, status, _| status == 'OK' }
      if failed.any?
        abort "#{failed.size} of #{results.size} ERPmine patches are NOT applied"
      else
        puts "#{results.size} ERPmine patches applied"
      end
    end
  end
end
