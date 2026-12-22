# An engine event in the shape the inbox understands. kind is :message, :revoked (message:
# { id: } of the one deleted for everyone), :receipt (message: { ids: } of messages we sent that
# WhatsApp's server confirmed), :connected, :disconnected or :ignored. A message has: id, phone, from_me, push_name, text and, for
# media, media: { file_type (:image/:video/:audio/:file), base64 or url, mime_type, filename }; for a
# location (current or live), location: { latitude, longitude, name, address }.
WhatsappQr::Event = Struct.new(:kind, :message, :phone_number, keyword_init: true) do
  def self.ignored
    new(kind: :ignored)
  end
end
