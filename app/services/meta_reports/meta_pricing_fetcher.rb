# What Meta itself counted and charged for the official inboxes in a period, from the
# WhatsApp Business account's pricing analytics (volume and cost per pricing category and
# day, in the account's billing currency). Asked once an hour per account and period; when
# Meta can't answer the report goes on with the KzChat count alone.
class MetaReports::MetaPricingFetcher
  CACHE_FOR = 1.hour
  TIMEOUT_SECONDS = 15
  GRAPH_URL = 'https://graph.facebook.com'.freeze

  pattr_initialize [:channels!, :since!, :until!, { time_zone: 'UTC' }]

  def perform
    accounts = channels.select { |channel| channel.provider_config['business_account_id'].present? }
                       .uniq { |channel| channel.provider_config['business_account_id'] }
    return { available: false } if accounts.empty?

    answers = accounts.map { |channel| cached_answer(channel) }
    summarize(answers.flat_map { |answer| answer[:points] }, answers.filter_map { |answer| answer[:currency] }.first)
  rescue HTTParty::Error, Net::OpenTimeout, Net::ReadTimeout, SocketError, Errno::ECONNREFUSED, RuntimeError => e
    Rails.logger.warn "[Meta report] pricing analytics unavailable: #{e.message}"
    { available: false, error: e.message.truncate(200) }
  end

  private

  def cached_answer(channel)
    waba_id = channel.provider_config['business_account_id']
    Rails.cache.fetch("kz_meta_pricing:#{waba_id}:#{since.to_i}:#{self.until.to_i}", expires_in: CACHE_FOR) { ask_meta(channel, waba_id) }
  end

  def ask_meta(channel, waba_id)
    response = HTTParty.get("#{base_url}/#{api_version}/#{waba_id}", query: { fields: fields }, timeout: TIMEOUT_SECONDS,
                                                                     headers: { 'Authorization' => "Bearer #{channel.template_access_token}" })
    raise response.parsed_response.dig('error', 'message').presence || "HTTP #{response.code}" unless response.success?

    points = Array(response.parsed_response.dig('pricing_analytics', 'data')).flat_map { |data| Array(data['data_points']) }
    { points: points, currency: response.parsed_response['currency'] }
  end

  def fields
    "currency,pricing_analytics.start(#{since.to_i}).end(#{self.until.to_i}).granularity(DAILY).dimensions([\"PRICING_CATEGORY\"])"
  end

  def summarize(points, currency)
    by_category = totals_by(points) { |point| point['pricing_category'].to_s.upcase }
    daily = totals_by(points) { |point| Time.zone.at(point['start'].to_i).in_time_zone(time_zone).to_date.to_s }
    { available: true, currency: currency, by_category: by_category, cost: by_category.values.sum { |totals| totals[:cost] }.round(4),
      daily: daily.sort.map { |day, totals| { day: day, **totals } } }
  end

  def totals_by(points)
    points.each_with_object(Hash.new { |hash, key| hash[key] = { volume: 0, cost: 0.0 } }) do |point, totals|
      add(totals[yield(point)], point)
    end
  end

  def add(totals, point)
    totals[:volume] += point['volume'].to_i
    totals[:cost] += point['cost'].to_f
  end

  def base_url
    ENV.fetch('WHATSAPP_CLOUD_BASE_URL', GRAPH_URL)
  end

  def api_version
    GlobalConfigService.load('WHATSAPP_API_VERSION', 'v22.0')
  end
end
