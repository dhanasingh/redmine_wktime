require 'csv'

class WkhrimportController < WkbaseController
  menu_item :wkattendance
  include WktimeHelper

  before_action :require_login
  before_action :check_import_perm

  MAX_ROWS = 5000

  def index
    @groups = WkHrImport.grouped
    @import_count = WkHrImport.all.size
    @recent_imports = WkHrAuditLog.where(:action => 'import.confirmed').recent.limit(20).to_a
  end

  # The standalone attendance import page (/hr/attendance/import).
  def attendance_new
    @import = WkHrImport.find('attendance')
  end

  def show
    @import = WkHrImport.find(params[:slug])
    if @import.nil?
      render_403
      return
    end
    @duplicate = false
  end

  def template
    import = WkHrImport.find(params[:slug])
    if import.nil?
      render_403
      return
    end
    lines = []
    lines << import.columns.map { |c| c[0] }.join(',')
    lines << import.columns.map { |c| c[2].to_s }.join(',')
    send_data(lines.join("\n"), :type => 'text/csv; header=present', :filename => "#{import.slug}_template.csv")
  end

  def upload
    @import = WkHrImport.find(params[:slug])
    if @import.nil? || !WkHrImport.supported?(@import)
      render_403
      return
    end

    file = params[:file]
    if file.blank?
      flash[:error] = l(:error_wk_import_no_file)
      redirect_to action: 'show', slug: @import.slug
      return
    end

    content = file.read.to_s
    content = content.force_encoding('UTF-8')
    unless content.valid_encoding?
      flash[:error] = l(:error_wk_import_encoding)
      redirect_to action: 'show', slug: @import.slug
      return
    end

    rows = []
    parse_errors = []
    begin
      table = CSV.parse(content, :headers => true, :col_sep => detect_separator(content))
      headers = table.headers.to_a.map { |h| h.to_s.strip.downcase }
      required = @import.columns.select { |c| c[1] }.map { |c| c[0] }
      missing = required - headers
      if missing.any?
        flash[:error] = l(:error_wk_import_missing_columns, :columns => missing.join(', '))
        redirect_to action: 'show', slug: @import.slug
        return
      end
      if table.size > MAX_ROWS
        flash[:error] = l(:error_wk_import_too_many_rows, :max => MAX_ROWS)
        redirect_to action: 'show', slug: @import.slug
        return
      end
      table.each_with_index do |row, idx|
        hash = {}
        headers.each_with_index { |h, i| hash[h] = row[i].to_s.strip }
        next if hash.values.all?(&:empty?)
        rows << hash
        parse_errors << l(:error_wk_import_row_required, :row => idx + 2) if required.any? { |col| hash[col].to_s.strip.empty? }
      end
    rescue CSV::MalformedCSVError => e
      flash[:error] = l(:error_wk_import_csv, :message => e.message)
      redirect_to action: 'show', slug: @import.slug
      return
    end

    @rows = rows
    @parse_errors = parse_errors
    @token = "#{User.current.id}-#{Time.current.to_i}-#{rand(100000)}"
    if parse_errors.empty?
      dir = Rails.root.join('tmp', 'wkhrimport')
      FileUtils.mkdir_p(dir)
      File.write(dir.join("#{@token}.json"), rows.to_json)
    end
    render :preview
  end

  def confirm
    @import = WkHrImport.find(params[:slug])
    if @import.nil? || !WkHrImport.supported?(@import)
      render_403
      return
    end
    token = params[:token].to_s
    unless token.start_with?("#{User.current.id}-")
      render_403
      return
    end
    path = Rails.root.join('tmp', 'wkhrimport', "#{token}.json")
    unless File.exist?(path)
      flash[:error] = l(:error_wk_import_expired)
      redirect_to action: 'show', slug: @import.slug
      return
    end
    rows = JSON.parse(File.read(path))
    File.delete(path) if File.exist?(path)

    result = WkHrImport.run(@import, rows)
    @created = result[:created]
    @skipped = result[:skipped]
    @errors = result[:errors]
    WkHrAuditLog.record!('import.confirmed', nil, { :record_type => @import.title, :created => @created, :skipped => @skipped })
    flash[:notice] = l(:notice_wk_import_done, :created => @created, :skipped => @skipped)
    render :result
  end

  private

  def check_import_perm
    render_403 unless validateERPPermission('A_EMP')
  end

  def detect_separator(content)
    first = content.lines.first.to_s
    return "\t" if first.count("\t") > first.count(',') && first.count("\t") > first.count(';')
    return ';' if first.count(';') > first.count(',')
    ','
  end
end
