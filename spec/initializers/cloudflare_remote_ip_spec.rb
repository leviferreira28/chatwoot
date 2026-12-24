require 'rails_helper'

describe CloudflareRemoteIp do
  let(:app) { ->(_env) { [200, {}, []] } }
  let(:middleware) { described_class.new(app) }

  def remote_ip_for(resolved, connecting_ip)
    env = { 'action_dispatch.remote_ip' => resolved, 'HTTP_CF_CONNECTING_IP' => connecting_ip }
    middleware.call(env)
    env['action_dispatch.remote_ip'].to_s
  end

  it 'sits right after the Rails remote IP middleware' do
    stack = Rails.application.middleware.middlewares
    expect(stack.index(described_class)).to eq(stack.index(ActionDispatch::RemoteIp) + 1)
  end

  it 'uses the visitor address when the request came through Cloudflare' do
    expect(remote_ip_for('104.22.10.60', '138.186.25.131')).to eq('138.186.25.131')
    expect(remote_ip_for('2606:4700::6810:1', '2804:14c::1')).to eq('2804:14c::1')
  end

  it 'ignores the header when the request did not come from Cloudflare' do
    expect(remote_ip_for('200.200.200.200', '1.2.3.4')).to eq('200.200.200.200')
  end

  it 'keeps the resolved address when the header is missing or invalid' do
    expect(remote_ip_for('172.71.10.35', nil)).to eq('172.71.10.35')
    expect(remote_ip_for('172.71.10.35', 'not-an-ip')).to eq('172.71.10.35')
  end
end
