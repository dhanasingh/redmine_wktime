# ERPmine - ERP for service industry
# Copyright (C) 2011-  Adhi software pvt ltd
#
# This program is free software; you can redistribute it and/or
# modify it under the terms of the GNU General Public License
# as published by the Free Software Foundation; either version 2
# of the License, or (at your option) any later version.
#
# This program is distributed in the hope that it will be useful,
# but WITHOUT ANY WARRANTY; without even the implied warranty of
# MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
# GNU General Public License for more details.
#
# You should have received a copy of the GNU General Public License
# along with this program; if not, write to the Free Software
# Foundation, Inc., 51 Franklin Street, Fifth Floor, Boston, MA  02110-1301, USA.

# CSV and vCard import for CRM contacts and accounts.
class WkcrmimportController < WkcrmController
  include WktimeHelper

  before_action :require_login
  skip_before_action :check_admin_perm

  def index
    unless check_permission
      render_403
      return
    end
    @result = session.delete(:wkcrm_import_result)
  end

  def create
    unless check_permission
      render_403
      return
    end
    kind = params[:kind].to_s == 'account' ? 'account' : 'contact'
    file_format = params[:import_format].to_s == 'vcard' ? 'vcard' : 'csv'
    uploaded = params[:import_file]
    if uploaded.blank? || !uploaded.respond_to?(:read)
      flash[:error] = l(:error_wk_crm_import_no_file)
      redirect_to action: 'index'
      return
    end
    text = uploaded.read.to_s.force_encoding('UTF-8')
    rows = file_format == 'vcard' ? parse_vcard(text) : parse_csv(text)
    result = kind == 'account' ? import_accounts(rows) : import_contacts(rows)
    session[:wkcrm_import_result] = result
    flash[:notice] = l(:notice_wk_crm_import_done, :created => result[:created], :skipped => result[:skipped])
    redirect_to action: 'index'
  end

  private

  # Deterministic CSV reader: comma separated, double quotes may wrap a field
  # and are doubled inside it. No regex.
  def parse_csv(text)
    lines = text.to_s.split("\n").map { |line| line.chomp("\r") }.reject { |line| line.strip.empty? }
    return [] if lines.empty?
    header = split_csv_line(lines.first).map { |name| name.strip.downcase }
    lines[1..].to_a.map do |line|
      values = split_csv_line(line)
      row = {}
      header.each_with_index { |name, index| row[name] = values[index].to_s.strip }
      row
    end
  end

  def split_csv_line(line)
    fields = []
    current = +''
    in_quotes = false
    index = 0
    while index < line.length
      char = line[index]
      if char == '"'
        if in_quotes && line[index + 1] == '"'
          current << '"'
          index += 1
        else
          in_quotes = !in_quotes
        end
      elsif char == ',' && !in_quotes
        fields << current
        current = +''
      else
        current << char
      end
      index += 1
    end
    fields << current
    fields
  end

  # Minimal vCard reader: N, FN, EMAIL, TEL and ORG are read.
  def parse_vcard(text)
    cards = []
    card = nil
    text.to_s.split("\n").each do |raw|
      line = raw.chomp("\r").strip
      next if line.empty?
      if line.upcase == 'BEGIN:VCARD'
        card = {}
      elsif line.upcase == 'END:VCARD'
        cards << card if card
        card = nil
      elsif !card.nil?
        separator = line.index(':')
        next if separator.nil?
        key = line[0, separator].split(';').first.to_s.upcase
        value = line[(separator + 1)..].to_s
        if key == 'N'
          parts = value.split(';')
          card['last_name'] = parts[0].to_s.strip
          card['first_name'] = parts[1].to_s.strip
        elsif key == 'FN'
          card['name'] = value.strip
        elsif key == 'EMAIL'
          card['email'] = value.strip
        elsif key == 'TEL'
          card['phone'] = value.strip
        elsif key == 'ORG'
          card['org'] = value.split(';').first.to_s.strip
        end
      end
    end
    cards
  end

  def import_contacts(rows)
    created = 0
    skipped = 0
    rows.each do |row|
      first_name = row['first_name'].to_s.strip
      last_name = row['last_name'].to_s.strip
      if last_name.empty? && row['name'].present?
        parts = row['name'].to_s.strip.split(' ')
        first_name = parts.shift.to_s if parts.size > 1
        last_name = parts.join(' ')
      end
      if last_name.empty?
        skipped += 1
        next
      end
      account = nil
      if row['account'].present?
        account = WkAccount.where('LOWER(name) = ?', row['account'].downcase).first ||
                  WkAccount.new(:name => row['account'], :account_type => 'A')
        account.save(:validate => false) if account.new_record?
      end
      contact = WkCrmContact.new(:first_name => first_name, :last_name => last_name, :contact_type => 'C',
                                 :account_id => account&.id, :title => row['title'].presence,
                                 :department => row['department'].presence, :assigned_user_id => User.current.id)
      if row['email'].present? || row['phone'].present?
        address = WkAddress.create(:email => row['email'].presence, :work_phone => row['phone'].presence)
        contact.address_id = address.id
      end
      if contact.save(:validate => false)
        created += 1
      else
        skipped += 1
      end
    end
    { :created => created, :skipped => skipped }
  end

  def import_accounts(rows)
    created = 0
    skipped = 0
    rows.each do |row|
      name = row['name'].to_s.strip
      if name.empty?
        skipped += 1
        next
      end
      next_record = WkAccount.where('LOWER(name) = ?', name.downcase).first
      if next_record.present?
        skipped += 1
        next
      end
      account = WkAccount.new(:name => name, :account_type => 'A',
                              :industry => row['industry'].presence, :description => row['description'].presence,
                              :assigned_user_id => User.current.id)
      if row['email'].present? || row['phone'].present?
        address = WkAddress.create(:email => row['email'].presence, :work_phone => row['phone'].presence)
        account.address_id = address.id
      end
      if account.save(:validate => false)
        created += 1
      else
        skipped += 1
      end
    end
    { :created => created, :skipped => skipped }
  end
end
