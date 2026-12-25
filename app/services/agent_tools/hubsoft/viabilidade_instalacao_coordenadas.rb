# Coverage at the point of a WhatsApp location. With a Google Maps key on the Tools screen,
# the point's address comes along for the agent to confirm with the customer before the
# registration; without one, the agent asks for the address.
class AgentTools::Hubsoft::ViabilidadeInstalacaoCoordenadas < AgentTools::Base
  NAME = 'viabilidade_instalacao_coordenadas'.freeze
  INTEGRATION = 'hubsoft'.freeze
  PARAMETERS = {
    type: 'object',
    properties: { latitude: { type: 'number', description: 'Latitude da localização enviada' },
                  longitude: { type: 'number', description: 'Longitude da localização enviada' } },
    required: %w[latitude longitude]
  }.freeze

  def perform(arguments)
    latitude, longitude = arguments.values_at('latitude', 'longitude').map { |value| Float(value.to_s, exception: false) }
    refuse!(text('sem_ponto')) unless latitude&.between?(-90, 90) && longitude&.between?(-180, 180)

    viable = AgentTools::Hubsoft::ViabilityCheck.new(hubsoft_client, setting.number('viabilidade_raio')).by_point(latitude, longitude)
    address = point_address(latitude, longitude)
    state.store!('endereco_instalacao' => address.to_h.merge('coordenadas' => "#{latitude},#{longitude}", 'viavel' => viable))
    answer(viable, address)
  end

  private

  def answer(viable, address)
    data = { 'viabilidade_instalacao' => viable, 'endereco' => address }
    return success(text(address ? 'viavel_confirmar' : 'viavel_sem_endereco'), data) if viable

    { 'success' => false, 'message' => text('inviavel'), 'acao' => 'escalar', 'data' => data }
  end

  def point_address(latitude, longitude)
    key = setting.google_maps_api_key
    return if key.blank?

    GoogleMaps::ReverseGeocode.new(key, latitude, longitude).perform
  rescue GoogleMaps::ReverseGeocode::Error => e
    Rails.logger.warn "[AgentTools] Google Maps did not answer (conversation #{context.conversation&.display_id}): #{e.message}"
    nil
  end
end
