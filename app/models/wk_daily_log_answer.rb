# frozen_string_literal: true

class WkDailyLogAnswer < ActiveRecord::Base
  belongs_to :daily_log, :class_name => 'WkDailyLog', :foreign_key => 'daily_log_id'

  validates_presence_of :daily_log_id
  validates_presence_of :answer, :if => :is_required?

  default_scope { order(:position, :id) }

  # True when the question was answered with something meaningful.
  def answered?
    answer.present?
  end
end
