# What KzNet reads from customers' WhatsApp messages besides the message itself:
# - a conversation started from a Click-to-WhatsApp ad is marked with the ad, since Meta
#   gives a free window for templates after it (the panel shows the badge and the deadline);
# - a contact without a picture gets the WhatsApp profile picture, fetched through an
#   unofficial (QR code) session, which the official API doesn't provide.
module MessageWhatsappExtras
  extend ActiveSupport::Concern

  AD_REFERRAL_KEY = 'ad_referral'.freeze
  WHATSAPP_CHANNELS = %w[Channel::Whatsapp Channel::Api].freeze

  included do
    after_create_commit :mark_conversation_from_ad, if: :incoming?
    after_create_commit :fetch_whatsapp_avatar, if: :incoming?
  end

  private

  def mark_conversation_from_ad
    referral = content_attributes['referral']
    return if referral.blank? || conversation.additional_attributes.to_h.key?(AD_REFERRAL_KEY)

    ad = { 'at' => created_at.to_i }.merge(referral.to_h.slice('headline', 'body', 'source_url', 'source_type', 'source_id').compact_blank)
    conversation.update!(additional_attributes: conversation.additional_attributes.to_h.merge(AD_REFERRAL_KEY => ad))
  end

  def fetch_whatsapp_avatar
    return unless sender.is_a?(Contact) && WHATSAPP_CHANNELS.include?(inbox.channel_type)
    return if sender.avatar.attached? || WhatsappQr::ContactAvatarService.recently_checked?(sender)

    WhatsappQr::ContactAvatarJob.perform_later(sender.id, inbox_id)
  end
end
