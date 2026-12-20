class WkPerformanceTemplateQuestion < ApplicationRecord
  KINDS = %w[text rating yes_no number].freeze
  ANSWERED_BY = %w[all self manager peer].freeze

  belongs_to :template, :class_name => 'WkPerformanceTemplate', :foreign_key => 'template_id'
  validates_presence_of :prompt
  validates_inclusion_of :kind, :in => KINDS
  validates_inclusion_of :answered_by, :in => ANSWERED_BY
end
