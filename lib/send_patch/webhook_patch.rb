# Non-ERPmine events fall through to core hooks_for.
module SendPatch
  module WebhookPatch
    ERP_PERM = {
      time:       {setting: 'wktime_enable_time_module', permissions: %w[A_TE_PRVLG], core_delivery: true},
      expense:    {setting: 'wktime_enable_expense_module', permissions: %w[A_TE_PRVLG], core_delivery: true},
      attendance: {setting: 'wktime_enable_attendance_module', permissions: %w[A_ATTEND]},
      crm:        {setting: 'wktime_enable_crm_module', permissions: %w[B_CRM_PRVLG A_CRM_PRVLG]},
      billing:    {setting: 'wktime_enable_billing_module', permissions: %w[M_BILL]},
      purchasing: {setting: 'wktime_enable_purchase_module', permissions: %w[B_PUR_PRVLG A_PUR_PRVLG]},
      inventory:  {setting: 'wktime_enable_inventory_module', permissions: %w[B_INV_PRVLG A_INV_PRVLG]},
      survey:     {setting: 'wktime_enable_survey_module', permissions: %w[E_SUR]}
    }.freeze

    ERP_EVENTS = {
      'wktime.submitted' => :time,
      'wktime.approved' => :time,
      'wktime.rejected' => :time,
      'issue.time_exceeded' => :time,
      'wkexpense.submitted' => :expense,
      'wkexpense.approved' => :expense,
      'wkexpense.rejected' => :expense,

      'wk_leave_req.requested' => :attendance,
      'wk_leave_req.approved' => :attendance,
      'wk_leave_req.rejected' => :attendance,

      'wk_lead.generated' => :crm,
      'wk_lead.converted' => :crm,
      'wk_opportunity.status_changed' => :crm,
      'wk_crm_activity.completed' => :crm,

      'wk_invoice.generated' => :billing,
      'wk_payment.received' => :billing,
      'wk_contract.signed' => :billing,

      'wk_rfq.created' => :purchasing,
      'wk_rfq_quote.received' => :purchasing,
      'wk_po_quote.generated' => :purchasing,
      'wk_invoice.supplier_received' => :purchasing,
      'wk_payment.supplier_sent' => :purchasing,

      'wk_shipment.received' => :inventory,
      'wk_asset_property.disposed' => :inventory,

      'wk_survey.closed' => :survey,
      'wk_survey.filled' => :survey
    }.freeze

    # Form grouping only; delivery uses the event keys.
    ERP_EVENT_GROUPS = [
      {
        label: :label_webhook_time_and_expense,
        default: 'Time & Expense',
        events: {
        'wktime.submitted' => {label: :webhook_event_time_submitted, default: 'Time Submitted'},
        'wktime.rejected' => {label: :webhook_event_time_rejected, default: 'Time Rejected'},
        'wktime.approved' => {label: :webhook_event_time_approved, default: 'Time Approved'},
        'issue.time_exceeded' => {label: :webhook_event_estimate_exceeded, default: 'Estimate Exceeded'},
        'wkexpense.submitted' => {label: :webhook_event_expense_submitted, default: 'Expense Submitted'},
        'wkexpense.approved' => {label: :webhook_event_expense_approved, default: 'Expense Approved'},
        'wkexpense.rejected' => {label: :webhook_event_expense_rejected, default: 'Expense Rejected'}
        }
      },
      {
        label: :label_webhook_hr,
        default: 'HR',
        events: {
        'wk_leave_req.requested' => {label: :webhook_event_leave_requested, default: 'Leave Requested'},
        'wk_leave_req.approved' => {label: :webhook_event_leave_approved, default: 'Leave Approved'},
        'wk_leave_req.rejected' => {label: :webhook_event_leave_rejected, default: 'Leave Rejected'}
        }
      },
      {
        label: :label_webhook_crm,
        default: 'CRM',
        events: {
        'wk_lead.generated' => {label: :webhook_event_lead_generated, default: 'Lead Generated'},
        'wk_lead.converted' => {label: :webhook_event_lead_converted, default: 'Lead Converted'},
        'wk_opportunity.status_changed' => {label: :webhook_event_opportunity_stage_changed, default: 'Opportunity Stage Changed'},
        'wk_crm_activity.completed' => {label: :webhook_event_sales_activity_completed, default: 'Sales Activity Completed'}
        }
      },
      {
        label: :label_webhook_billing,
        default: 'Billing',
        events: {
        'wk_invoice.generated' => {label: :webhook_event_invoice_generated, default: 'Invoice Generated'},
        'wk_payment.received' => {label: :webhook_event_payment_received, default: 'Payment Received'},
        'wk_contract.signed' => {label: :webhook_event_contract_signed, default: 'Contract Signed'}
        }
      },
      {
        label: :label_webhook_purchasing,
        default: 'Purchasing',
        events: {
        'wk_rfq.created' => {label: :webhook_event_rfq_created, default: 'RFQ Created'},
        'wk_rfq_quote.received' => {label: :webhook_event_quote_received, default: 'Quote Received'},
        'wk_po_quote.generated' => {label: :webhook_event_po_generated, default: 'PO Generated'},
        'wk_invoice.supplier_received' => {label: :webhook_event_supplier_invoice_received, default: 'Supplier Invoice Received'},
        'wk_payment.supplier_sent' => {label: :webhook_event_supplier_payment_sent, default: 'Supplier Payment Sent'}
        }
      },
      {
        label: :label_webhook_inventory,
        default: 'Inventory',
        events: {
        'wk_shipment.received' => {label: :webhook_event_goods_received, default: 'Goods Received'},
        'wk_asset_property.disposed' => {label: :webhook_event_asset_disposed, default: 'Asset Disposed'}
        }
      },
      {
        label: :label_webhook_survey,
        default: 'Survey',
        events: {
        'wk_survey.closed' => {label: :webhook_event_survey_closed, default: 'Survey Closed'},
        'wk_survey.filled' => {label: :webhook_event_survey_filled, default: 'Survey Filled'}
        }
      }
    ].freeze
    ERP_EVENT_NAMES = ERP_EVENT_GROUPS.flat_map { |group| group[:events].keys }.freeze

    class << self
      def rule_for(event)
        ERP_PERM[ERP_EVENTS[event]]
      end

      def project_scoped?(event)
        rule = rule_for(event)
        rule.nil? || rule[:core_delivery]
      end

      def module_enabled?(rule)
        Setting.plugin_redmine_wktime[rule[:setting]].to_i == 1
      end

      def permitted?(user, rule)
        (erp_permission_codes(user) & rule[:permissions]).any?
      end

      # Webhook owner's ERP group permissions (as validateERPPermission).
      def erp_permission_codes(user)
        user.instance_variable_get(:@wktime_webhook_permissions) ||
          user.instance_variable_set(
            :@wktime_webhook_permissions,
            WkGroupPermission
              .where(group_id: user.groups.select(:id))
              .joins(:permission)
              .distinct
              .pluck('wk_permissions.short_name')
          )
      end
    end

    def self.included(base)
      base.singleton_class.prepend(ClassMethods)
      base.prepend(InstanceMethods)
    end

    module InstanceMethods
      def erpmine_setable_event_groups
        available_events = setable_event_names
        webhook_user = user || User.current
        ERP_EVENT_GROUPS.filter_map do |group|
          visible_events = group[:events].select do |name, _event|
            available_events.include?(name) && erpmine_event_visible_to?(name, webhook_user)
          end
          group.merge(events: visible_events) if visible_events.any?
        end
      end

      def non_erpmine_setable_events
        setable_events.each_with_object({}) do |(type, actions), groups|
          visible_actions = actions.reject { |action| ERP_EVENT_NAMES.include?("#{type}.#{action}") }
          groups[type] = visible_actions if visible_actions.any?
        end
      end

      private

      def erpmine_event_visible_to?(event, webhook_user)
        rule = WebhookPatch.rule_for(event)
        return true unless rule

        WebhookPatch.module_enabled?(rule) && WebhookPatch.permitted?(webhook_user, rule)
      end
    end

    module ClassMethods
      def hooks_for(event, object)
        rule = WebhookPatch.rule_for(event.to_s)

        if rule && !rule[:core_delivery]
          if WebhookPatch.module_enabled?(rule)
            erpmine_hooks(event, rule)
          else
            []
          end
        else
          super
        end
      end

      private

      def erpmine_hooks(event, rule)
        Webhook.active
          .eager_load(:user)
          .where(users: {status: User::STATUS_ACTIVE})
          .to_a
          .select { |hook| hook.events.include?(event) && WebhookPatch.permitted?(hook.user, rule) }
      end
    end
  end
end
