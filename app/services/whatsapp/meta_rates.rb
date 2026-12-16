# Meta's per-message rates for Brazil (USD), as published for October 1, 2026. Since that
# date every delivered message is charged: templates by category and non-template
# ("service") messages too, after each business number's free tier of service messages a
# month. Update these when Meta publishes a new rate card.
module Whatsapp::MetaRates
  EFFECTIVE_ON = '2026-10-01'.freeze
  FREE_SERVICE_PER_NUMBER = 1000
  BRAZIL_USD = {
    'MARKETING' => 0.07188,
    'UTILITY' => 0.00782,
    'AUTHENTICATION' => 0.00782,
    'SERVICE' => 0.0068
  }.freeze

  def self.for(category)
    BRAZIL_USD.fetch(category.to_s.upcase, BRAZIL_USD['SERVICE'])
  end
end
