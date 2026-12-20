class WkPerformanceTemplate < ApplicationRecord
  has_many :questions, -> { order(:position) }, :class_name => 'WkPerformanceTemplateQuestion', :foreign_key => 'template_id', :dependent => :destroy

  validates_presence_of :name
  accepts_nested_attributes_for :questions, :allow_destroy => true

  scope :active, -> { where(:active => true) }

  # Rating options for a review: max_rating entries, each labelled with the
  # matching entry of rating_labels when one is given.
  def rating_options
    max = max_rating.to_i
    max = 5 if max <= 0
    labels = rating_labels.to_s.split(',').map(&:strip)
    (1..max).map do |value|
      label = labels[value - 1].to_s
      [label.empty? ? value.to_s : "#{value} - #{label}", value]
    end
  end

  def self.default_rating_options
    (1..5).map { |value| [value.to_s, value] }
  end

  # Review kinds this template asks for.
  def review_kinds
    kinds = []
    kinds << 'self' if include_self
    kinds << 'manager' if include_manager
    kinds << 'peer' if include_peers
    kinds
  end
end
