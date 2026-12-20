class TemplateKind < ActiveRecord::Migration[5.2]
  def change
    add_column :wk_onboarding_templates, :kind, :string, :default => 'onboarding', :null => false
  end
end
