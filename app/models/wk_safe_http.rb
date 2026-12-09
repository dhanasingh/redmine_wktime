# Guards outbound HTTP(S) requests against Server-Side Request Forgery.
# Allows only http/https to public addresses, blocks private/loopback/
# link-local/multicast ranges and well-known service ports.
require 'net/http'
require 'uri'
require 'resolv'
require 'ipaddr'

module WkSafeHttp
  ALLOWED_SCHEMES = %w[http https].freeze
  BLOCKED_PORTS = [0, 22, 23, 25, 135, 139, 445, 1433, 1521, 3306, 3389, 5432, 6379, 9200, 11211].freeze
  DENIED_RANGES = [
    IPAddr.new('0.0.0.0/8'),
    IPAddr.new('100.64.0.0/10'),
    IPAddr.new('192.0.0.0/24'),
    IPAddr.new('192.0.2.0/24'),
    IPAddr.new('198.18.0.0/15'),
    IPAddr.new('198.51.100.0/24'),
    IPAddr.new('203.0.113.0/24'),
    IPAddr.new('169.254.0.0/16'),
    IPAddr.new('240.0.0.0/4'),
    IPAddr.new('::1/128'),
    IPAddr.new('fc00::/7'),
    IPAddr.new('fe80::/10'),
    IPAddr.new('ff00::/8')
  ].freeze

  module_function

  def parse(url)
    URI.parse(url.to_s)
  rescue URI::InvalidURIError, ArgumentError
    nil
  end

  def safe_url?(url)
    uri = parse(url)
    return false if uri.nil?
    return false unless ALLOWED_SCHEMES.include?(uri.scheme.to_s.downcase)
    return false if uri.host.to_s.strip.empty?
    return false if BLOCKED_PORTS.include?(uri.port)
    return false if uri.userinfo.present?

    addresses = addresses_for(uri.host)
    return false if addresses.empty?

    addresses.all? { |address| public_ip?(address) }
  end

  def get(url, open_timeout: 5, read_timeout: 10)
    return nil unless safe_url?(url)

    uri = parse(url)
    request_uri = uri.path.to_s.empty? ? '/' : uri.path
    request_uri = request_uri + '?' + uri.query if uri.query.present?

    Net::HTTP.start(
      uri.host, uri.port,
      use_ssl: uri.scheme.to_s.downcase == 'https',
      open_timeout: open_timeout, read_timeout: read_timeout
    ) do |http|
      http.request(Net::HTTP::Get.new(request_uri))
    end
  end

  def post_json(url, payload, open_timeout: 5, read_timeout: 5)
    return nil unless safe_url?(url)

    uri = parse(url)
    request_uri = uri.path.to_s.empty? ? '/' : uri.path
    request_uri = request_uri + '?' + uri.query if uri.query.present?

    request = Net::HTTP::Post.new(request_uri, 'Content-Type' => 'application/json')
    request.body = payload

    Net::HTTP.start(
      uri.host, uri.port,
      use_ssl: uri.scheme.to_s.downcase == 'https',
      open_timeout: open_timeout, read_timeout: read_timeout
    ) do |http|
      http.request(request)
    end
  end

  def addresses_for(host)
    literal = begin
      IPAddr.new(host)
    rescue StandardError
      nil
    end
    return [host] if literal

    Resolv.getaddresses(host).to_a
  rescue StandardError
    []
  end

  def public_ip?(address_string)
    ip = IPAddr.new(address_string)
    return false if ip.loopback?
    return false if ip.private?
    return false if ip.link_local?

    DENIED_RANGES.none? { |range| range.include?(ip) }
  rescue StandardError
    false
  end
end
