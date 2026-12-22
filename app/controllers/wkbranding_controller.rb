require 'base64'

# HR branding: the company logo shown in the sidebar, as on the scraped
# hr_branding page (upload, replace, remove).
class WkbrandingController < WkbaseController
  menu_item :wkattendance
  include WktimeHelper

  LOGO_LIMIT = 512 * 1024

  before_action :require_login

  def index
    return render_403 unless validateERPPermission('A_EMP')
    @branding = settings
    @show_logo = self.class.show_logo?
  end

  def save
    return render_403 unless validateERPPermission('A_EMP')
    current = settings
    current = {} if params[:remove_logo].to_s == '1'
    upload = params[:logo]
    if upload.present? && upload.respond_to?(:read)
      content_type = upload.respond_to?(:content_type) ? upload.content_type.to_s : ''
      data = upload.read
      if !%w[image/png image/jpeg image/svg+xml].include?(content_type)
        flash[:error] = l(:error_wk_branding_logo_type)
        redirect_to action: 'index'
        return
      end
      if data.bytesize > LOGO_LIMIT
        flash[:error] = l(:error_wk_branding_logo_size)
        redirect_to action: 'index'
        return
      end
      current = current.merge('logo_filename' => upload.original_filename.to_s,
                              'logo_content_type' => content_type,
                              'logo_data' => Base64.strict_encode64(data))
    end
    write(current)
    flash[:notice] = l(:notice_successful_update)
    redirect_to action: 'index'
  end

  # Serves the stored logo image.
  def logo
    current = settings
    if current['logo_data'].blank?
      render_404
      return
    end
    send_data(Base64.decode64(current['logo_data']),
              :type => current['logo_content_type'].presence || 'image/png', :disposition => 'inline')
  end

  # The plugin setting that turns the logo on for the HR pages (General tab of
  # the plugin settings); it is on unless it was switched off.
  def self.show_logo?
    raw = (Setting.plugin_redmine_wktime || {})['wktime_show_logo']
    raw.to_s != '0'
  end

  private

  # Stored in the plugin settings, the way Redmine keeps plugin configuration.
  def settings
    raw = (Setting.plugin_redmine_wktime || {})['hr_branding']
    raw.is_a?(Hash) ? raw : {}
  end

  def write(values)
    Setting.plugin_redmine_wktime = (Setting.plugin_redmine_wktime || {}).merge('hr_branding' => values)
  end
end
