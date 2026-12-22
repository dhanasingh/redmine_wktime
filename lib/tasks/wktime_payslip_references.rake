namespace :redmine do
  namespace :wktime do
    desc 'Fill the payslip reference and SHA-256 for payslips created before the reference generator'
    task :payslip_references => :environment do
      filled = 0
      WkPayslip.where(:reference => [nil, '']).order(:issued_on, :id).find_each do |payslip|
        payslip.assign_reference!
        payslip.update(:sha256 => payslip.content_digest) if payslip.sha256.blank?
        filled += 1 if payslip.reference.present?
      end
      puts "Payslip references filled: #{filled}"
    end
  end
end
