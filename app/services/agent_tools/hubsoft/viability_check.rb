# Asks HubSoft's mapping whether there is coverage (a project within the radius set on the
# Tools screen) at an address or a map point. Any compatible project means coverage, as in
# the n8n flow.
class AgentTools::Hubsoft::ViabilityCheck
  pattr_initialize :client, :radius

  def by_address(address)
    viable?(tipo_busca: 'endereco', endereco: address)
  end

  def by_point(latitude, longitude)
    viable?(tipo_busca: 'coordenadas', latitude: latitude, longitude: longitude)
  end

  private

  def viable?(query)
    response = client.post('mapeamento/viabilidade/consultar', query.merge(raio: radius, detalhar_portas: false))
    # Without coverage HubSoft sends a sentence instead of the list of projects
    projects = response.dig('resultado', 'projetos')
    projects.is_a?(Array) && projects.any?
  rescue Hubsoft::Client::EmptyResult
    false
  end
end
