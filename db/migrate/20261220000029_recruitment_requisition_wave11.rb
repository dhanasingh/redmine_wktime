class RecruitmentRequisitionWave11 < ActiveRecord::Migration[5.2]
  def up
    unless column_exists?(:wk_recruitment_requisitions, :closing_reason)
      add_column :wk_recruitment_requisitions, :closing_reason, :string
    end
  end

  def down
    remove_column :wk_recruitment_requisitions, :closing_reason if column_exists?(:wk_recruitment_requisitions, :closing_reason)
  end
end
