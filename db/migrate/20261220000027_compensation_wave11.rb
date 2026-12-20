class CompensationWave11 < ActiveRecord::Migration[5.2]
  def up
    unless column_exists?(:wk_compensation_components, :tags)
      add_column :wk_compensation_components, :tags, :string
      add_column :wk_compensation_components, :valid_to, :date
    end
  end

  def down
    %i[tags valid_to].each do |c|
      remove_column :wk_compensation_components, c if column_exists?(:wk_compensation_components, c)
    end
  end
end
