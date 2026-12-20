class RecruitmentPostingWave11 < ActiveRecord::Migration[5.2]
  def up
    unless column_exists?(:wk_recruitment_requisitions, :internal_posting)
      add_column :wk_recruitment_requisitions, :internal_posting, :boolean, :default => false
      add_column :wk_recruitment_requisitions, :posting_everyone, :boolean, :default => false
      add_column :wk_recruitment_requisitions, :posting_group_ids, :string
      add_column :wk_recruitment_requisitions, :posting_user_ids, :string
      add_column :wk_recruitment_requisitions, :posting_project_ids, :string
      add_column :wk_recruitment_requisitions, :posting_department_ids, :string
    end
  end

  def down
    %i[internal_posting posting_everyone posting_group_ids posting_user_ids posting_project_ids
       posting_department_ids].each do |c|
      remove_column :wk_recruitment_requisitions, c if column_exists?(:wk_recruitment_requisitions, c)
    end
  end
end
