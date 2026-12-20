namespace :wktime do
  desc 'Close attendance punches that were never clocked out, using each attendance policy auto_close_hours'
  task :close_open_attendance => :environment do
    closed = WkAttendancePolicy.close_stale_entries
    puts "Closed #{closed} open attendance record(s)."
  end
end
