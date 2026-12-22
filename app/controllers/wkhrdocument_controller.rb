class WkhrdocumentController < WkbaseController
  menu_item :wkattendance
  include WktimeHelper

  before_action :require_login
  before_action :check_hr_document_perm

  def index
    @categories = WkHrDocumentCategory.order(:name).to_a
    @users = User.active.order(:firstname, :lastname).to_a
    @q = params[:q].to_s.strip
    @employee_id = params[:employee_id].presence
    @category_id = params[:category_id].presence
    @status = params[:status].presence
    scope = WkHrDocument.includes(:user, :category).recent
    if @q.present?
      needle = @q.downcase
      ids = @users.select do |u|
        u.name.to_s.downcase.include?(needle) || u.login.to_s.downcase.include?(needle) ||
          u.mail.to_s.downcase.include?(needle)
      end.map(&:id)
      scope = scope.where(:user_id => ids)
    end
    scope = scope.where(:user_id => @employee_id) if @employee_id.present?
    scope = scope.where(:category_id => @category_id) if @category_id.present?
    case @status
    when 'expired' then scope = scope.where('expires_on IS NOT NULL AND expires_on < ?', Date.current)
    when 'expiring' then scope = scope.where(:expires_on => Date.current..(Date.current + 30))
    when 'all' then scope = scope.where('expires_on IS NULL OR expires_on >= ?', Date.current)
    when 'unacknowledged' then scope = scope.where(:requires_acknowledgement => true)
    end
    @document_count = scope.count
    @pages = Paginator.new @document_count, per_page_option, params['page']
    @documents = scope.limit(@pages.per_page).offset(@pages.offset).to_a
    @departments = WkCrmEnumeration.where(:enum_type => 'DP').pluck(:id, :name).to_h
    @user_departments = WkUser.where(:user_id => @documents.map(&:user_id)).pluck(:user_id, :department_id).to_h
  end

  def new
    @document = WkHrDocument.new(:confidentiality => 'normal', :visible_to_employee => true)
    load_form_options
  end

  def edit
    @document = WkHrDocument.find_by(:id => params[:id])
    if @document.nil?
      render_403
      return
    end
    load_form_options
  end

  def save
    document = params[:id].present? ? WkHrDocument.find_by(:id => params[:id]) : WkHrDocument.new
    if document.nil?
      render_403
      return
    end
    attrs = params[:document] || {}
    document.user_id = attrs[:user_id]
    document.category_id = attrs[:category_id].presence
    document.title = attrs[:title]
    document.issued_on = attrs[:issued_on].presence
    document.expires_on = attrs[:expires_on].presence
    document.confidentiality = attrs[:confidentiality].presence || 'normal'
    document.visible_to_employee = attrs[:visible_to_employee].to_s == '1'
    document.requires_acknowledgement = attrs[:requires_acknowledgement].to_s == '1'
    document.description = attrs[:description]
    document.created_by_user_id = User.current.id if document.new_record?
    if document.save
      store_version(document) if params[:document].present? && params[:document][:file].present?
      flash[:notice] = l(:notice_successful_update)
      redirect_to action: 'index'
    else
      flash[:error] = document.errors.full_messages.join('<br>')
      @document = document
      load_form_options
      render(document.new_record? ? :new : :edit)
    end
  end

  # Sends the file of the current version (or of the requested version) back.
  def download
    document = WkHrDocument.find_by(:id => params[:id])
    if document.nil?
      render_403
      return
    end
    attachment_id = params[:version_id].present? ? WkHrDocumentVersion.find_by(:id => params[:version_id])&.attachment_id : document.attachment_id
    attachment = attachment_id.present? ? Attachment.find_by(:id => attachment_id) : nil
    if attachment.nil?
      flash[:error] = l(:error_wk_document_no_file)
      redirect_to action: 'index'
      return
    end
    send_file(attachment.diskfile, :filename => attachment.filename, :type => attachment.content_type)
  end

  def destroy
    WkHrDocument.find_by(:id => params[:id])&.destroy
    flash[:notice] = l(:notice_successful_delete)
    redirect_to action: 'index'
  end

  def show
    @document = WkHrDocument.find_by(:id => params[:id])
    if @document.nil?
      render_404
      return
    end
    @category = @document.category_id.present? ? WkHrDocumentCategory.find_by(:id => @document.category_id) : nil
    @versions = WkHrDocumentVersion.where(:document_id => @document.id).recent.to_a
    @attachment = @document.attachment_id.present? ? Attachment.find_by(:id => @document.attachment_id) : nil
  end

  def categories
    @categories = WkHrDocumentCategory.order(:name).to_a
  end

  def category_new
    @category = WkHrDocumentCategory.new(:confidentiality => 'normal', :visible_to_employee => true, :active => true)
    render :category_form
  end

  def category_edit
    @category = WkHrDocumentCategory.find_by(:id => params[:id])
    if @category.nil?
      render_404
      return
    end
    render :category_form
  end

  def category_save
    category = params[:id].present? ? WkHrDocumentCategory.find_by(:id => params[:id]) : WkHrDocumentCategory.new
    if category.nil?
      render_403
      return
    end
    attrs = params[:category] || {}
    category.name = attrs[:name]
    category.code = attrs[:code]
    category.confidentiality = attrs[:confidentiality].presence || 'normal'
    category.default_validity_months = attrs[:default_validity_months].presence
    category.sort_order = attrs[:sort_order].presence
    category.retention_note = attrs[:retention_note]
    category.visible_to_employee = attrs[:visible_to_employee].to_s == '1'
    category.active = if attrs.key?(:status)
                        attrs[:status].to_s == 'active'
                      else
                        attrs[:active].to_s == '1'
                      end
    if category.save
      flash[:notice] = l(:notice_successful_update)
    else
      flash[:error] = category.errors.full_messages.join('<br>')
    end
    redirect_to action: 'categories'
  end

  def category_destroy
    category = WkHrDocumentCategory.find_by(:id => params[:id])
    if category.nil?
      flash[:error] = l(:notice_not_authorized)
    elsif category.documents.exists?
      flash[:error] = l(:error_wk_document_category_in_use)
    else
      category.destroy
      flash[:notice] = l(:notice_successful_delete)
    end
    redirect_to action: 'categories'
  end

  private

  # Stores the uploaded file as an attachment and records it as the next
  # version of the document.
  def store_version(document)
    uploaded = params[:document][:file]
    return nil unless uploaded.respond_to?(:original_filename)
    attachment = Attachment.new(:file => uploaded, :author => User.current, :filename => uploaded.original_filename)
    attachment.container_type = 'WkHrDocument'
    attachment.container_id = document.id
    return nil unless attachment.save
    version = WkHrDocumentVersion.new(:document_id => document.id,
                                      :version => WkHrDocumentVersion.next_version(document.id),
                                      :file_name => attachment.filename, :attachment_id => attachment.id,
                                      :uploaded_by_user_id => User.current.id, :uploaded_on => Date.current,
                                      :note => params[:document][:version_note])
    version.save
    document.update_columns(:attachment_id => attachment.id, :file_name => attachment.filename)
    version
  end

  def check_hr_document_perm
    render_403 unless validateERPPermission('A_EMP') || validateERPPermission('A_ATTEND')
  end

  def load_form_options
    @users = User.active.order(:firstname, :lastname).to_a
    @categories = WkHrDocumentCategory.where(:active => true).order(:name).to_a
    @versions = @document.present? && @document.persisted? ? WkHrDocumentVersion.where(:document_id => @document.id).recent.to_a : []
  end
end
