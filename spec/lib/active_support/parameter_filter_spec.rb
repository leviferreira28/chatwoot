require 'rails_helper'

# The KzChat log filters (config/initializers/filter_parameter_logging.rb)
RSpec.describe ActiveSupport::ParameterFilter do
  let(:filter) { described_class.new(Rails.application.config.filter_parameters) }

  it 'hides who signed and the contract links of a ZapSign webhook, keeping the event and document' do
    payload = { 'event_type' => 'doc_signed', 'name' => 'Termo SCM', 'signed_file' => 'https://s3/x.pdf',
                'signers' => [{ 'name' => 'Maria', 'email' => 'maria@example.com', 'ip' => '177.1.2.3', 'sign_url' => 'https://z/1' }],
                'signer_who_signed' => { 'name' => 'Maria', 'geo_latitude' => '-12.1' } }

    filtered = filter.filter(payload)

    expect(filtered).to include('event_type' => 'doc_signed', 'name' => 'Termo SCM')
    expect(filtered.values_at('signed_file', 'signers', 'signer_who_signed')).to all(eq('[FILTERED]'))
  end

  it 'hides the signature, code and location sent from a signing page, and the access code of the QR Code' do
    filtered = filter.filter('signature' => 'data:image/png;base64,AAA', 'code' => '123456', 'accepted' => true,
                             'location' => { 'latitude' => -12.1 }, '_secretCode' => 'K7QX-82MD', 'channel' => 'email')

    expect(filtered).to eq('signature' => '[FILTERED]', 'code' => '[FILTERED]', 'accepted' => true, 'location' => '[FILTERED]',
                           '_secretCode' => '[FILTERED]', 'channel' => 'email')
  end
end
