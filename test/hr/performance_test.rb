require_relative '../wktime_test_helper'

class WkPerformanceTest < WktimeTestCase
  setup do
    @employee = create_test_user('perf_emp')
    @template = WkPerformanceTemplate.create!(:name => 'Tpl', :max_rating => 5, :include_self => true,
                                              :include_manager => true, :include_peers => false)
    @q1 = @template.questions.create!(:prompt => 'Q1', :kind => 'rating', :weight => 2, :required => true)
    @q2 = @template.questions.create!(:prompt => 'Q2', :kind => 'rating', :weight => 1, :required => false)
  end

  test 'score is the weighted average of numeric answers, normalised to 100' do
    review = WkPerformanceReview.create!(:employee_id => @employee.id, :template_id => @template.id, :kind => 'manager', :status => 'draft')
    review.answers.create!(:question_id => @q1.id, :prompt => 'Q1', :text => '4')
    review.answers.create!(:question_id => @q2.id, :prompt => 'Q2', :text => '5')
    assert_in_delta 86.67, review.computed_score, 0.01  # (4*2 + 5*1) / 3 = 4.333 of 5
  end

  test 'score falls back to the overall rating when no answer is numeric' do
    review = WkPerformanceReview.create!(:employee_id => @employee.id, :template_id => @template.id, :kind => 'self',
                                         :rating => 4, :status => 'draft')
    assert_in_delta 80.0, review.computed_score, 0.01
    assert_nil WkPerformanceReview.new(:employee_id => @employee.id, :kind => 'self').computed_score
  end

  test 'rating outside the template scale is rejected' do
    review = WkPerformanceReview.new(:employee_id => @employee.id, :template_id => @template.id, :kind => 'self', :rating => 9)
    refute review.valid?
    review.rating = 4
    assert review.valid?
  end

  test 'template decides which review kinds are spawned' do
    assert_equal %w[self manager], @template.review_kinds
    @template.update(:include_peers => true)
    assert_equal %w[self manager peer], @template.review_kinds
    @template.update(:include_self => false, :include_manager => false, :include_peers => false)
    assert_empty @template.review_kinds
  end

  test 'parent goal progress rolls up the average of its children' do
    parent = WkPerformanceGoal.create!(:employee_id => @employee.id, :title => 'Parent', :goal_scope => 'employee',
                                       :status => 'active', :progress => 0)
    WkPerformanceGoal.create!(:employee_id => @employee.id, :title => 'C1', :goal_scope => 'employee',
                              :status => 'active', :progress => 60, :parent_goal_id => parent.id)
    WkPerformanceGoal.create!(:employee_id => @employee.id, :title => 'C2', :goal_scope => 'employee',
                              :status => 'active', :progress => 80, :parent_goal_id => parent.id)
    WkPerformanceGoal.rollup_parent!(parent.id)
    assert_in_delta 70.0, parent.reload.progress, 0.01
  end

  test 'yes/no answers count as the top of the scale and zero' do
    template = WkPerformanceTemplate.create!(:name => 'YesNo', :max_rating => 4)
    yes_q = template.questions.create!(:prompt => 'On time?', :kind => 'yes_no', :weight => 1, :required => true)
    no_q = template.questions.create!(:prompt => 'Missed targets?', :kind => 'yes_no', :weight => 1, :required => false)
    review = WkPerformanceReview.create!(:employee_id => @employee.id, :template_id => template.id, :kind => 'manager', :status => 'draft')
    review.answers.create!(:question_id => yes_q.id, :prompt => 'On time?', :text => 'Yes')
    review.answers.create!(:question_id => no_q.id, :prompt => 'Missed targets?', :text => 'No')
    # (4 + 0) / 2 = 2 of 4 -> 50 %
    assert_in_delta 50.0, review.computed_score, 0.01
  end

  test 'roll-up is capped at 100' do
    parent = WkPerformanceGoal.create!(:employee_id => @employee.id, :title => 'P', :goal_scope => 'employee',
                                       :status => 'active', :progress => 0)
    WkPerformanceGoal.create!(:employee_id => @employee.id, :title => 'C', :goal_scope => 'employee',
                              :status => 'active', :progress => 150, :parent_goal_id => parent.id)
    WkPerformanceGoal.rollup_parent!(parent.id)
    assert_equal 100.0, parent.reload.progress.to_f
  end

  test 'roll-up weights the children by their weightage when one is set' do
    parent = WkPerformanceGoal.create!(:employee_id => @employee.id, :title => 'P', :goal_scope => 'employee',
                                       :status => 'active', :progress => 0)
    WkPerformanceGoal.create!(:employee_id => @employee.id, :title => 'Heavy', :goal_scope => 'employee',
                              :status => 'active', :progress => 20, :weightage => 3, :parent_goal_id => parent.id)
    WkPerformanceGoal.create!(:employee_id => @employee.id, :title => 'Light', :goal_scope => 'employee',
                              :status => 'active', :progress => 100, :weightage => 1, :parent_goal_id => parent.id)
    WkPerformanceGoal.rollup_parent!(parent.id)
    assert_in_delta 40.0, parent.reload.progress, 0.01  # (20*3 + 100*1) / 4
  end
end
