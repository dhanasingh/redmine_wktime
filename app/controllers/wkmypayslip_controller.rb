class WkmypayslipController < WkbaseController
  menu_item :wkpayroll
  include WktimeHelper

  before_action :require_login

  # An employee only ever sees and downloads their own payslips.
  def index
    @payslips = WkPayslip.where(:user_id => User.current.id).recent.to_a
    @total_net = @payslips.sum { |p| p.net.to_f }.round(2)
  end
end
