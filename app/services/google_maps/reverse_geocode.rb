# The address of a map point, from Google's Geocoding API, split by the type of each part
# (Google orders the parts differently from place to place, so a position is not reliable)
class GoogleMaps::ReverseGeocode
  class Error < StandardError; end

  URL = 'https://maps.googleapis.com/maps/api/geocode/json'.freeze
  TIMEOUT_SECONDS = 10
  PARTS = {
    'logradouro' => %w[route], 'numero' => %w[street_number], 'bairro' => %w[sublocality_level_1 sublocality neighborhood],
    'cidade' => %w[administrative_area_level_2 locality], 'cep' => %w[postal_code]
  }.freeze

  pattr_initialize :api_key, :latitude, :longitude

  def perform
    result = Array(request['results']).first
    return if result.nil?

    components = Array(result['address_components'])
    PARTS.transform_values { |types| long_name(components, types) }
         .merge('uf' => short_name(components, 'administrative_area_level_1'), 'endereco_completo' => result['formatted_address'])
  end

  private

  def request
    response = HTTParty.get(URL, query: { latlng: "#{latitude},#{longitude}", language: 'pt-BR', key: api_key }, timeout: TIMEOUT_SECONDS)
    body = response.parsed_response.is_a?(Hash) ? response.parsed_response : {}
    raise Error, body['error_message'].presence || body['status'].to_s unless response.success? && body['status'].in?(%w[OK ZERO_RESULTS])

    body
  rescue HTTParty::Error, SocketError, SystemCallError, Timeout::Error, OpenSSL::SSL::SSLError => e
    raise Error, e.message.truncate(150)
  end

  def long_name(components, types)
    types.lazy.filter_map { |type| components.find { |part| Array(part['types']).include?(type) } }.first&.dig('long_name')
  end

  def short_name(components, type)
    components.find { |part| Array(part['types']).include?(type) }&.dig('short_name')
  end
end
