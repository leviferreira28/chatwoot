# Raised when an unofficial WhatsApp engine cannot be reached or refuses a request; the
# message is shown to the admin or stored on the failed message
class WhatsappQr::Error < StandardError; end
