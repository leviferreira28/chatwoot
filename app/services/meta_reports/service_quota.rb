# Meta's free tier for service (non-template) messages: each business phone number has
# FREE_SERVICE_PER_NUMBER delivered service messages a month for free, and Meta charges from
# the next one. The linked session's messages don't go through Meta, so they don't use the
# tier; the saving is what they would have added to the bill on top of the official ones.
class MetaReports::ServiceQuota
  # counts: { [inbox_id, linked?, month] => total } of delivered service messages
  pattr_initialize [:counts!]

  def official_cost
    months.sum { |month| billable(month[:official]) } * rate
  end

  def saving
    months.sum { |month| billable(month[:official] + month[:linked]) - billable(month[:official]) } * rate
  end

  private

  # One entry per number (inbox) and calendar month
  def months
    @months ||= begin
      grouped = Hash.new { |hash, key| hash[key] = { official: 0, linked: 0 } }
      counts.each do |(inbox_id, linked, month), total|
        grouped[[inbox_id, month]][linked ? :linked : :official] += total
      end
      grouped.values
    end
  end

  def billable(total)
    [total - Whatsapp::MetaRates::FREE_SERVICE_PER_NUMBER, 0].max
  end

  def rate
    Whatsapp::MetaRates.for('SERVICE')
  end
end
