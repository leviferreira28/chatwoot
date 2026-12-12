# Cities of a Brazilian state from IBGE, for picking the city of a municipal holiday.
# The list changes rarely, so it is kept in the cache for a month.
class Holidays::IbgeCities
  URL = 'https://servicodados.ibge.gov.br/api/v1/localidades/estados/%<state>s/municipios'.freeze
  CACHE_TTL = 30.days
  TIMEOUT_SECONDS = 10

  def self.for(state)
    Rails.cache.fetch("holidays/ibge_cities/#{state}", expires_in: CACHE_TTL, skip_nil: true) do
      response = HTTParty.get(format(URL, state: state), timeout: TIMEOUT_SECONDS)
      response.success? ? response.parsed_response.pluck('nome').sort : nil
    end
  rescue HTTParty::Error, Net::OpenTimeout, Net::ReadTimeout, SocketError, JSON::ParserError => e
    Rails.logger.warn "[Holidays] IBGE cities of #{state} unavailable: #{e.message}"
    nil
  end
end
