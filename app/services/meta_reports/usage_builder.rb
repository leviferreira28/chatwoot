# "Relatórios › Meta": what the official WhatsApp inboxes sent in a period, by the way
# it went out. In hybrid mode a message confirmed by the linked (unofficial) session costs
# nothing at Meta; one sent by the official API costs Meta's rate (Whatsapp::MetaRates):
# templates by category, non-template messages at the service rate after each number's free
# tier (MetaReports::ServiceQuota). The saving is what the linked messages would have added
# to that. Meta's own volume and cost (MetaReports::MetaPricingFetcher) come beside it.
class MetaReports::UsageBuilder
  # Matched to Meta's echo, or confirmed by WhatsApp's server ack before an echo came
  LINKED_STATES = [Whatsapp::HybridSendService::SENT, Whatsapp::HybridSendService::CONFIRMED].freeze
  SERVICE = 'SERVICE'.freeze

  pattr_initialize [:account!, :since!, :until!, { inbox_id: nil, time_zone: 'UTC' }]

  def perform
    counts = delivered.group(state_node, category_node).count
    {
      inboxes: official_inboxes.map { |inbox| { id: inbox.id, name: inbox.name } },
      rates: { effective_on: Whatsapp::MetaRates::EFFECTIVE_ON, usd: Whatsapp::MetaRates::BRAZIL_USD },
      linked: linked_count(counts), official: official_counts(counts), failed: failed_counts, daily: daily,
      **money(counts),
      meta: meta_numbers
    }
  end

  private

  # Estimated cost at Meta and the hybrid mode's saving, after each number's free tier
  def money(counts)
    {
      cost_usd: (template_cost(counts) + service_quota.official_cost).round(4),
      saving_usd: service_quota.saving.round(4),
      free_service_per_number: Whatsapp::MetaRates::FREE_SERVICE_PER_NUMBER
    }
  end

  def meta_numbers
    MetaReports::MetaPricingFetcher.new(channels: official_inboxes.map(&:channel), since: since, until: self.until, time_zone: time_zone).perform
  end

  # Service messages per number and calendar month, linked or official
  def service_quota
    @service_quota ||= MetaReports::ServiceQuota.new(
      counts: delivered.where(category_node.eq(nil)).group(:inbox_id, linked_flag).group_by_month(:created_at, time_zone: time_zone).count
    )
  end

  def linked_flag
    Arel::Nodes::Grouping.new(Arel::Nodes::In.new(state_node, LINKED_STATES.map { |state| Arel::Nodes.build_quoted(state) }))
  end

  def official_inboxes
    @official_inboxes ||= begin
      channels = Channel::Whatsapp.where(account_id: account.id, provider: 'whatsapp_cloud').select(:id)
      inboxes = account.inboxes.where(channel_type: 'Channel::Whatsapp', channel_id: channels)
      inbox_id.present? ? inboxes.where(id: inbox_id) : inboxes
    end
  end

  # Without Message's default order, which a grouped count can't take
  def sent
    account.messages.unscope(:order)
           .where(inbox_id: official_inboxes.select(:id), message_type: :outgoing, private: false, created_at: since..self.until)
  end

  def delivered
    sent.where.not(status: :failed)
  end

  def table
    Message.arel_table
  end

  def state_node
    content_attribute('hybrid_state')
  end

  # content_attributes is a json column holding the hash serialized as a JSON string (Message
  # stores it), so it is read back as jsonb before taking a key, as Message.not_forwarded does
  def content_attribute(key)
    as_text = Arel::Nodes::InfixOperation.new('#>>', table[:content_attributes], Arel::Nodes.build_quoted('{}'))
    as_jsonb = Arel::Nodes::NamedFunction.new('CAST', [Arel::Nodes::As.new(as_text, Arel.sql('jsonb'))])
    Arel::Nodes::InfixOperation.new('->>', as_jsonb, Arel::Nodes.build_quoted(key))
  end

  def category_node
    params = Arel::Nodes::InfixOperation.new('->', table[:additional_attributes], Arel::Nodes.build_quoted('template_params'))
    Arel::Nodes::InfixOperation.new('->>', params, Arel::Nodes.build_quoted('category'))
  end

  def linked_count(counts)
    counts.sum { |(state, _category), total| LINKED_STATES.include?(state) ? total : 0 }
  end

  # By category: SERVICE for non-template messages, the template's category otherwise
  def official_counts(counts)
    counts.each_with_object(Hash.new(0)) do |((state, category), total), result|
      next if LINKED_STATES.include?(state)

      result[category.presence&.upcase || SERVICE] += total
    end
  end

  def template_cost(counts)
    official_counts(counts).except(SERVICE).sum { |category, total| total * Whatsapp::MetaRates.for(category) }
  end

  # Failed messages, and those Meta couldn't deliver to the number (Whatsapp::DeliveryError)
  def failed_counts
    failed = sent.where(status: :failed)
    error = content_attribute('external_error')
    { total: failed.count, undeliverable: failed.where(error.matches("#{Whatsapp::DeliveryError::UNDELIVERABLE}:%")).count }
  end

  # Messages per day, linked and official, in the account's reporting time zone
  def daily
    days = Hash.new { |hash, day| hash[day] = { linked: 0, official: 0 } }
    daily_counts.each do |(is_linked, day), total|
      days[day.to_s][is_linked ? :linked : :official] += total
    end
    days.sort.map { |day, totals| { day: day, **totals } }
  end

  def daily_counts
    delivered.group(linked_flag).group_by_day(:created_at, time_zone: time_zone).count
  end
end
