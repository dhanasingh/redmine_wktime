require File.expand_path('../../test_helper', __FILE__)

class WkSafeHttpTest < ActiveSupport::TestCase
  def test_blocks_loopback
    assert_not WkSafeHttp.safe_url?('http://127.0.0.1/admin')
    assert_not WkSafeHttp.safe_url?('http://localhost/')
    assert_not WkSafeHttp.safe_url?('http://[::1]/')
  end

  def test_blocks_private_ranges
    assert_not WkSafeHttp.safe_url?('http://10.0.0.5/')
    assert_not WkSafeHttp.safe_url?('http://192.168.1.1/')
    assert_not WkSafeHttp.safe_url?('http://172.16.0.1/')
  end

  def test_blocks_link_local_metadata_endpoint
    assert_not WkSafeHttp.safe_url?('http://169.254.169.254/latest/meta-data/')
  end

  def test_blocks_non_http_schemes
    assert_not WkSafeHttp.safe_url?('ftp://example.com/file')
    assert_not WkSafeHttp.safe_url?('file:///etc/passwd')
    assert_not WkSafeHttp.safe_url?('gopher://example.com/')
  end

  def test_blocks_credentials_in_url
    assert_not WkSafeHttp.safe_url?('https://user:pass@93.184.216.34/')
  end

  def test_blocks_service_ports
    assert_not WkSafeHttp.safe_url?('http://93.184.216.34:5432/')
    assert_not WkSafeHttp.safe_url?('http://93.184.216.34:6379/')
  end

  def test_allows_public_ip_literal
    assert WkSafeHttp.safe_url?('https://93.184.216.34/')
  end

  def test_rejects_invalid_urls
    assert_not WkSafeHttp.safe_url?('')
    assert_not WkSafeHttp.safe_url?('not a url')
    assert_not WkSafeHttp.safe_url?(nil)
  end

  def test_get_returns_nil_for_blocked_url
    assert_nil WkSafeHttp.get('http://127.0.0.1:9200/')
  end

  def test_post_json_returns_nil_for_blocked_url
    assert_nil WkSafeHttp.post_json('http://169.254.169.254/', '{}')
  end
end
