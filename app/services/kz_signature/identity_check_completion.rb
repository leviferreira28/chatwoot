# The identity check's question to the AI credential, with the document and selfie pictures
# in the user message: as image parts for OpenAI-style services (OpenAI, Gemini, compatible)
# and as image blocks for Anthropic.
class KzSignature::IdentityCheckCompletion < Credentials::ChatCompletion
  # images: [{ mime_type:, data: }]
  def initialize(images:, **options)
    super(**options)
    @images = images
  end

  private

  def user_content
    return [*@images.map { |image| anthropic_image(image) }, { type: 'text', text: prompt }] if credential.provider == 'anthropic'

    [{ type: 'text', text: prompt }, *@images.map { |image| openai_image(image) }]
  end

  def openai_image(image)
    { type: 'image_url', image_url: { url: "data:#{image[:mime_type]};base64,#{Base64.strict_encode64(image[:data])}" } }
  end

  def anthropic_image(image)
    { type: 'image', source: { type: 'base64', media_type: image[:mime_type], data: Base64.strict_encode64(image[:data]) } }
  end
end
