namespace :redmine do
  namespace :wktime do
    desc 'Generate the next invoice for recurring customer invoices whose next recurrence date has arrived'
    task :generate_recurring_invoices => :environment do
      today = Date.current
      generated = 0
      skipped = 0

      WkInvoice.where(invoice_type: 'I', is_recurring: true).find_each do |invoice|
        next_date = invoice.next_recurrence_date
        if next_date.nil? || next_date > today
          skipped += 1
          next
        end

        already_generated = WkInvoice.where(
          parent_type: invoice.parent_type,
          parent_id: invoice.parent_id,
          invoice_type: invoice.invoice_type,
          start_date: next_date
        ).exists?
        if already_generated
          skipped += 1
          next
        end

        copy = invoice.build_recurring_copy
        if copy.save
          generated += 1
        else
          skipped += 1
        end
      end

      puts "Recurring invoices generated: #{generated}, skipped: #{skipped}"
    end
  end
end
