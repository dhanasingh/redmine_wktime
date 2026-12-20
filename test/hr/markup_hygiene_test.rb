require_relative '../wktime_test_helper'

# Layout hygiene of the views: every table header cell carries a scope and no
# view wires behaviour through an inline on* attribute (the delegated handlers
# live in assets/javascripts/wk_data_actions.js).
class MarkupHygieneTest < WktimeTestCase
  VIEWS = File.expand_path('../../app/views', __dir__)

  def each_view
    Dir.glob(File.join(VIEWS, '**', '*.erb')).sort.each do |path|
      yield path, File.read(path, :encoding => 'utf-8')
    end
  end

  # Drop HTML and ERB comments so a commented-out tag is not reported.
  def strip_comments(source)
    out = source.dup
    out = out.gsub(/<!--.*?-->/m, '')
    out.gsub(/<%#.*?%>/m, '')
  end

  test 'every th carries a scope' do
    offenders = []
    each_view do |path, source|
      strip_comments(source).scan(/<th\b[^>]*>/) do |tag|
        offenders << "#{path}: #{tag}" unless tag.include?('scope=')
      end
    end
    assert_equal [], offenders, "th without scope:\n#{offenders.first(10).join("\n")}"
  end

  test 'no view carries an inline on* attribute' do
    offenders = []
    each_view do |path, source|
      strip_comments(source).scan(/\bon(?:click|change|keydown|keyup|mouseover|blur|focus)\s*=\s*["']/) do
        offenders << path
      end
    end
    assert_equal [], offenders.uniq.sort, 'inline handlers remain in these views'
  end

  # link_to_function / button_to_function emit onclick="...": the views must use
  # link_to with data-wk-action instead.
  test 'no view uses the helper functions that render onclick' do
    offenders = []
    each_view do |path, source|
      body = strip_comments(source)
      offenders << path if body.include?('link_to_function') || body.include?('button_to_function')
    end
    assert_equal [], offenders.uniq.sort, 'link_to_function / button_to_function remain'
  end

  test 'the delegated handler script is included on every page' do
    header = File.read(File.join(VIEWS, 'wkbase', '_base_header.html.erb'), :encoding => 'utf-8')
    assert_includes header, "javascript_include_tag 'wk_data_actions'"

    js = File.read(File.expand_path('../../assets/javascripts/wk_data_actions.js', __dir__), :encoding => 'utf-8')
    used = []
    each_view do |_path, source|
      source.scan(/data-wk-action\s*=>?\s*['"]([a-z-]+)['"]/) { |m| used << m[0] }
      source.scan(/:wk_action\s*=>\s*['"]([a-z-]+)['"]/) { |m| used << m[0] }
    end
    used.uniq.sort.each do |action|
      assert_includes js, "'#{action}'", "no handler for data-wk-action=#{action}"
    end
  end
end
