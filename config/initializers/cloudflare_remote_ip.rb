# kzchat2 sits behind Cloudflare and Traefik. Traefik does not trust the X-Forwarded-For sent by
# Cloudflare, so request.remote_ip ended up as a Cloudflare edge address for every visitor
# (signature audit trails, access logs and Rack::Attack throttles). When the address Rails
# resolved belongs to Cloudflare, take the visitor address Cloudflare sends in CF-Connecting-IP.
# Requests that do not come from Cloudflare keep the resolved address, so the header cannot be forged.
class CloudflareRemoteIp
  # https://www.cloudflare.com/ips-v4/ and https://www.cloudflare.com/ips-v6/
  RANGES = %w[
    173.245.48.0/20 103.21.244.0/22 103.22.200.0/22 103.31.4.0/22 141.101.64.0/18
    108.162.192.0/18 190.93.240.0/20 188.114.96.0/20 197.234.240.0/22 198.41.128.0/17
    162.158.0.0/15 104.16.0.0/13 104.24.0.0/14 172.64.0.0/13 131.0.72.0/22
    2400:cb00::/32 2606:4700::/32 2803:f800::/32 2405:b500::/32 2405:8100::/32
    2a06:98c0::/29 2c0f:f248::/32
  ].map { |range| IPAddr.new(range) }.freeze

  def initialize(app)
    @app = app
  end

  def call(env)
    visitor = visitor_ip(env)
    env['action_dispatch.remote_ip'] = visitor if visitor
    @app.call(env)
  end

  private

  def visitor_ip(env)
    resolved = env['action_dispatch.remote_ip'].to_s
    return unless cloudflare?(resolved)

    candidate = env['HTTP_CF_CONNECTING_IP'].to_s.strip
    IPAddr.new(candidate).to_s if candidate.present?
  rescue IPAddr::InvalidAddressError
    nil
  end

  def cloudflare?(address)
    ip = IPAddr.new(address)
    RANGES.any? { |range| range.include?(ip) }
  rescue IPAddr::InvalidAddressError
    false
  end
end

Rails.application.config.middleware.insert_after ActionDispatch::RemoteIp, CloudflareRemoteIp
