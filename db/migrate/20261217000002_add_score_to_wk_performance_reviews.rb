class AddScoreToWkPerformanceReviews < ActiveRecord::Migration[7.0]
  def up
    add_column :wk_performance_reviews, :score, :decimal, :precision => 6, :scale => 2 unless column_exists?(:wk_performance_reviews, :score)
  end

  def down
    remove_column :wk_performance_reviews, :score if column_exists?(:wk_performance_reviews, :score)
  end
end
