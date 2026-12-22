class WkPayslip < ApplicationRecord
  STATUSES = %w[draft issued paid superseded withdrawn].freeze
  belongs_to :user
  belongs_to :payroll_run, :class_name => 'WkPayrollRun', :foreign_key => 'payroll_run_id', :optional => true
  validates_presence_of :user_id, :period_name
  validates_inclusion_of :status, :in => STATUSES
  has_many :lines, -> { order(:sort_order, :id) }, :class_name => 'WkPayslipLine', :foreign_key => 'payslip_id', :dependent => :destroy

  scope :recent, -> { order(:issued_on => :desc, :id => :desc) }

  def calculated?
    calculated_at.present?
  end

  # Gross and deductions are the sums of the earning and deduction lines, so a
  # manual line changes the totals too.
  def recalculate_totals!
    gross_total = lines.where(:kind => 'earning').sum(:amount).to_f
    deduction_total = lines.where(:kind => 'deduction').sum(:amount).to_f
    update(:gross => gross_total.round(2), :deductions => deduction_total.round(2),
           :net => (gross_total - deduction_total).round(2))
  end

  # Company shown next to a payslip: the payslip's own company column, else the
  # legal entity the employee belongs to (wk_users.legal_entity_id).
  def company_name
    return company if company.present?
    wk = WkUser.where(:user_id => user_id).first
    return '' if wk.nil? || wk.legal_entity_id.blank?
    WkCrmEnumeration.where(:id => wk.legal_entity_id).pluck(:name).first.to_s
  end

  # Root payslip of a revision chain: the row whose revision_of_id is nil.
  def root_payslip_id
    revision_of_id.presence || id
  end

  # Every payslip of the chain, oldest revision first.
  def revisions
    root = root_payslip_id
    WkPayslip.where(:id => root).or(WkPayslip.where(:revision_of_id => root)).order(:revision, :id).to_a
  end

  # Reference without the reissue suffix (-R2 -> base).
  def root_reference
    text = reference.to_s
    idx = text.rindex('-R')
    return text if idx.nil?
    tail = text[(idx + 2)..-1].to_s
    return text if tail.empty? || tail.chars.any? { |ch| ch < '0' || ch > '9' }
    text[0...idx]
  end

  # Reference from the legal entity's pattern, e.g. {ENTITY}-{YYYY}{MM}-{NUMBER:6}.
  def assign_reference!(on_date = nil)
    return reference if reference.present?
    entity = WkPayslipEntity.where(:status => 'active').order(:id).first
    return nil if entity.nil?
    date = on_date || issued_on || Date.current
    pattern = entity.reference_pattern.presence || WkPayslipEntity::DEFAULT_REFERENCE_PATTERN
    prefix = pattern.split('{NUMBER:6}').first.to_s
    prefix = prefix.gsub('{ENTITY}', entity.code.to_s).gsub('{YYYY}', date.strftime('%Y')).gsub('{MM}', date.strftime('%m'))
    number = WkPayslip.where('reference LIKE ?', "#{prefix}%").count + 1
    base = pattern.sub('{NUMBER:6}', '%06d' % number).gsub('{ENTITY}', entity.code.to_s)
                   .gsub('{YYYY}', date.strftime('%Y')).gsub('{MM}', date.strftime('%m'))
    update(:reference => base)
    base
  end

  # SHA-256 of the issued content, shown on the payslip page.
  def content_digest
    parts = [reference.to_s, period_name.to_s, user_id.to_s, gross.to_s, deductions.to_s, net.to_s]
    parts += lines.to_a.map { |l| [l.code, l.kind, l.basis, l.amount.to_s].join('|') }
    Digest::SHA256.hexdigest(parts.join("\n"))
  end

  # Scrap behaviour: a reissue is a new revision with the current payroll data,
  # and the previous payslip is marked as replaced (superseded).
  def reissue!
    next_revision = revision.to_i + 1
    copy = WkPayslip.new(attributes.slice('user_id', 'payroll_run_id', 'period_name', 'gross', 'deductions', 'net',
                                          'company', 'payment_date', 'currency', 'calculated_at', 'pages'))
    copy.status = 'issued'
    copy.revision = next_revision
    copy.revision_of_id = root_payslip_id
    copy.issued_on = Date.current
    base_ref = root_reference
    copy.reference = base_ref.blank? ? nil : "#{base_ref}-R#{next_revision}"
    copy.save!
    lines.to_a.each do |line|
      copy.lines.create!(line.attributes.slice('component_id', 'code', 'name', 'kind', 'basis', 'amount', 'source', 'sort_order', 'note'))
    end
    copy.update(:sha256 => copy.content_digest)
    update(:status => 'superseded')
    copy
  end

  # Status as the scrap labels it: superseded rows read "Replaced".
  def status_label
    status == 'superseded' ? 'replaced' : status
  end
end
