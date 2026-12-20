class WkPerformanceReviewAnswer < ApplicationRecord
  belongs_to :review, :class_name => 'WkPerformanceReview', :foreign_key => 'review_id'
  belongs_to :question, :class_name => 'WkPerformanceTemplateQuestion', :foreign_key => 'question_id', :optional => true
  validates_presence_of :review_id
end
