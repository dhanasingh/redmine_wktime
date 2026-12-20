class CreateWave4Tables < ActiveRecord::Migration[6.1]
  def change
    unless table_exists?(:wk_performance_cycles)
      create_table :wk_performance_cycles do |t|
        t.string  :name, null: false
        t.date    :starts_on
        t.date    :ends_on
        t.string  :status, default: 'draft', null: false
        t.timestamps null: false
      end
    end

    unless table_exists?(:wk_performance_templates)
      create_table :wk_performance_templates do |t|
        t.string  :name, null: false
        t.text    :description
        t.integer :max_rating, default: 5
        t.string  :rating_labels
        t.boolean :include_self, default: true, null: false
        t.boolean :include_manager, default: true, null: false
        t.boolean :include_peers, default: false, null: false
        t.boolean :active, default: true, null: false
        t.timestamps null: false
      end
    end

    unless table_exists?(:wk_performance_template_questions)
      create_table :wk_performance_template_questions do |t|
        t.integer :template_id, null: false
        t.string  :section_title
        t.text    :prompt, null: false
        t.string  :kind, default: 'text', null: false
        t.string  :answered_by, default: 'all', null: false
        t.integer :weight, default: 1
        t.boolean :required, default: false, null: false
        t.integer :position, default: 0
        t.timestamps null: false
      end
      add_index :wk_performance_template_questions, [:template_id, :position], name: 'idx_wk_perf_tpl_questions'
    end

    unless table_exists?(:wk_performance_reviews)
      create_table :wk_performance_reviews do |t|
        t.integer  :cycle_id
        t.integer  :employee_id, null: false
        t.integer  :reviewer_id
        t.integer  :template_id
        t.string   :kind, default: 'manager', null: false
        t.string   :status, default: 'draft', null: false
        t.decimal  :rating, :precision => 5, :scale => 2
        t.text     :achievements
        t.text     :strengths
        t.text     :improvement_areas
        t.text     :skills_acquired
        t.text     :training_completed
        t.text     :career_goals
        t.text     :comments
        t.date     :due_on
        t.datetime :submitted_at
        t.timestamps null: false
      end
      add_index :wk_performance_reviews, [:cycle_id, :employee_id]
    end

    unless table_exists?(:wk_performance_review_answers)
      create_table :wk_performance_review_answers do |t|
        t.integer :review_id, null: false
        t.integer :question_id
        t.string  :prompt
        t.text    :text
        t.timestamps null: false
      end
    end

    unless table_exists?(:wk_performance_goals)
      create_table :wk_performance_goals do |t|
        t.integer  :employee_id, null: false
        t.integer  :department_id
        t.integer  :cycle_id
        t.integer  :parent_goal_id
        t.string   :title, null: false
        t.text     :description
        t.string   :goal_scope, default: 'employee', null: false
        t.string   :target
        t.string   :measurement_method
        t.decimal  :target_value, :precision => 12, :scale => 2
        t.decimal  :actual_value, :precision => 12, :scale => 2
        t.string   :unit
        t.decimal  :weightage, :precision => 6, :scale => 2
        t.date     :period_start
        t.date     :period_end
        t.text     :manager_feedback
        t.integer  :progress, default: 0
        t.string   :status, default: 'active', null: false
        t.timestamps null: false
      end
      add_index :wk_performance_goals, [:employee_id, :status]
    end

    unless table_exists?(:wk_performance_goal_checkins)
      create_table :wk_performance_goal_checkins do |t|
        t.integer :goal_id, null: false
        t.integer :progress
        t.string  :status
        t.text    :note
        t.integer :user_id
        t.timestamps null: false
      end
    end

    unless table_exists?(:wk_performance_plans)
      create_table :wk_performance_plans do |t|
        t.integer :employee_id, null: false
        t.string  :title, null: false
        t.date    :period_start
        t.date    :period_end
        t.integer :objectives_met, default: 0
        t.integer :objectives_total, default: 0
        t.string  :status, default: 'active', null: false
        t.text    :notes
        t.timestamps null: false
      end
    end

    unless table_exists?(:wk_performance_recommendations)
      create_table :wk_performance_recommendations do |t|
        t.integer :employee_id, null: false
        t.integer :cycle_id
        t.string  :outcome, default: 'none', null: false
        t.text    :notes
        t.string  :status, default: 'draft', null: false
        t.integer :created_by_user_id
        t.timestamps null: false
      end
    end

    unless table_exists?(:wk_recruitment_requisitions)
      create_table :wk_recruitment_requisitions do |t|
        t.string  :title, null: false
        t.string  :reference
        t.integer :department_id
        t.integer :position_id
        t.integer :location_id
        t.string  :employment_type
        t.integer :headcount, default: 1
        t.date    :target_start
        t.integer :hiring_manager_id
        t.string  :recruiter_ids
        t.text    :description
        t.boolean :internal_posting, default: false, null: false
        t.boolean :allow_internal_applications, default: true, null: false
        t.boolean :allow_referrals, default: false, null: false
        t.string  :posting_visibility, default: 'everyone', null: false
        t.string  :status, default: 'draft', null: false
        t.timestamps null: false
      end
      add_index :wk_recruitment_requisitions, :status
    end

    unless table_exists?(:wk_recruitment_stages)
      create_table :wk_recruitment_stages do |t|
        t.string  :name, null: false
        t.string  :code
        t.string  :stage_kind, default: 'screening', null: false
        t.string  :color
        t.integer :sort_order, default: 0
        t.string  :status, default: 'active', null: false
        t.timestamps null: false
      end
    end

    unless table_exists?(:wk_recruitment_candidates)
      create_table :wk_recruitment_candidates do |t|
        t.string  :first_name, null: false
        t.string  :last_name, null: false
        t.string  :email
        t.string  :phone
        t.string  :source
        t.date    :consent_on
        t.text    :notes
        t.string  :cv_file_name
        t.timestamps null: false
      end
    end

    unless table_exists?(:wk_recruitment_applications)
      create_table :wk_recruitment_applications do |t|
        t.integer  :requisition_id, null: false
        t.integer  :candidate_id, null: false
        t.integer  :stage_id
        t.string   :status, default: 'active', null: false
        t.date     :applied_on
        t.text     :rejection_reason
        t.timestamps null: false
      end
      add_index :wk_recruitment_applications, [:requisition_id, :candidate_id], unique: true, name: 'idx_wk_rec_app_unique'
    end

    unless table_exists?(:wk_recruitment_approvals)
      create_table :wk_recruitment_approvals do |t|
        t.integer  :requisition_id, null: false
        t.integer  :approver_id
        t.string   :status, default: 'pending', null: false
        t.text     :comment
        t.datetime :decided_at
        t.timestamps null: false
      end
    end

    unless table_exists?(:wk_compensation_components)
      create_table :wk_compensation_components do |t|
        t.string  :code, null: false
        t.string  :name, null: false
        t.string  :kind, default: 'earning', null: false
        t.string  :calculation, default: 'fixed', null: false
        t.decimal :default_amount, :precision => 12, :scale => 2
        t.decimal :percent, :precision => 8, :scale => 3
        t.string  :percent_of
        t.text    :formula
        t.string  :input_code
        t.decimal :rate, :precision => 10, :scale => 4
        t.string  :labels
        t.string  :rounding, default: 'none', null: false
        t.integer :rounding_precision, default: 2
        t.integer :sort_order, default: 0
        t.string  :country_code
        t.date    :effective_from
        t.text    :note
        t.boolean :prorate, default: false, null: false
        t.boolean :recurring, default: true, null: false
        t.string  :status, default: 'active', null: false
        t.timestamps null: false
      end
    end

    unless table_exists?(:wk_compensation_structures)
      create_table :wk_compensation_structures do |t|
        t.string  :code, null: false
        t.string  :name, null: false
        t.string  :currency, default: 'EUR'
        t.string  :country_code
        t.string  :status, default: 'active', null: false
        t.text    :description
        t.timestamps null: false
      end
    end

    unless table_exists?(:wk_compensation_structure_lines)
      create_table :wk_compensation_structure_lines do |t|
        t.integer :structure_id, null: false
        t.integer :component_id, null: false
        t.string  :use, default: 'yes', null: false
        t.decimal :amount, :precision => 12, :scale => 2
        t.decimal :percent, :precision => 8, :scale => 3
        t.string  :formula
        t.integer :sort_order, default: 0
        t.timestamps null: false
      end
    end

    unless table_exists?(:wk_compensation_revisions)
      create_table :wk_compensation_revisions do |t|
        t.integer :employee_id, null: false
        t.date    :effective_from
        t.string  :pay_basis, default: 'monthly', null: false
        t.decimal :base_amount, :precision => 12, :scale => 2
        t.string  :currency, default: 'EUR'
        t.decimal :hours_per_period, :precision => 6, :scale => 2
        t.integer :structure_id
        t.integer :payroll_group_id
        t.string  :reason_code
        t.text    :justification
        t.string  :status, default: 'draft', null: false
        t.integer :created_by_user_id
        t.timestamps null: false
      end
      add_index :wk_compensation_revisions, [:employee_id, :effective_from], :name => 'idx_wk_comp_revisions_emp_eff'
    end

    unless table_exists?(:wk_workforce_allocations)
      create_table :wk_workforce_allocations do |t|
        t.integer :project_id, null: false
        t.integer :employee_id, null: false
        t.string  :role_name
        t.date    :start_on, null: false
        t.date    :end_on
        t.decimal :allocation_percent, :precision => 6, :scale => 2
        t.decimal :allocated_hours, :precision => 8, :scale => 2
        t.string  :allocation_mode, default: 'percent', null: false
        t.boolean :critical, default: false, null: false
        t.string  :status, default: 'planned', null: false
        t.text    :notes
        t.timestamps null: false
      end
      add_index :wk_workforce_allocations, [:employee_id, :start_on]
    end

    unless table_exists?(:wk_workforce_conflicts)
      create_table :wk_workforce_conflicts do |t|
        t.integer :employee_id, null: false
        t.integer :project_id
        t.string  :kind, default: 'overallocation', null: false
        t.string  :severity, default: 'warning', null: false
        t.string  :state, default: 'open', null: false
        t.date    :from_date
        t.date    :to_date
        t.text    :note
        t.timestamps null: false
      end
    end
  end
end
