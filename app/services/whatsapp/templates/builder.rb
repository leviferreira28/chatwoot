# Turns the "Criar modelo" form into the components Meta's message_templates API takes, and
# checks Meta's rules before sending (names, sizes, variables with examples, button limits), so
# the agent sees the problem in KzChat instead of a rejection later.
class Whatsapp::Templates::Builder
  class Error < StandardError; end

  CATEGORIES = %w[UTILITY MARKETING].freeze
  HEADER_FORMATS = %w[NONE TEXT IMAGE VIDEO DOCUMENT].freeze
  MEDIA_FORMATS = %w[IMAGE VIDEO DOCUMENT].freeze
  BUTTON_TYPES = %w[QUICK_REPLY URL PHONE_NUMBER COPY_CODE].freeze
  BUTTON_LIMITS = { 'QUICK_REPLY' => 10, 'URL' => 2, 'PHONE_NUMBER' => 1, 'COPY_CODE' => 1 }.freeze
  MAX_BUTTONS = 10
  LIMITS = { body: 1024, header: 60, footer: 60, button: 25, url: 2000, code: 15 }.freeze
  NAME_FORMAT = /\A[a-z0-9_]{1,512}\z/
  VARIABLE = /\{\{(\d+)\}\}/

  # form: name, language, category, header_format, header_text, header_example, body,
  # body_examples (one per variable), footer, buttons [{type, text, url, url_example, phone_number, code}]
  def initialize(form)
    @form = form.to_h.deep_stringify_keys
  end

  def name
    @form['name'].to_s.strip
  end

  def language
    @form['language'].presence || 'pt_BR'
  end

  def category
    @form['category'].to_s.upcase
  end

  def header_format
    (@form['header_format'].presence || 'NONE').to_s.upcase
  end

  def media_header?
    MEDIA_FORMATS.include?(header_format)
  end

  # The request body for Meta; media headers need the handle of the uploaded example file
  def request_body(header_handle: nil)
    validate!
    { name: name, language: language, category: category,
      components: [header_component(header_handle), body_component, footer_component, buttons_component].compact }
  end

  def validate!
    fail_with(:name) unless NAME_FORMAT.match?(name)
    fail_with(:category) unless CATEGORIES.include?(category)
    fail_with(:header_format) unless HEADER_FORMATS.include?(header_format)
    validate_texts!
    validate_variables!(body, body_examples)
    validate_buttons!
  end

  private

  def body
    @form['body'].to_s.strip
  end

  def body_examples
    Array(@form['body_examples']).map { |example| example.to_s.strip }
  end

  def footer
    @form['footer'].to_s.strip
  end

  def header_text
    @form['header_text'].to_s.strip
  end

  def buttons
    Array(@form['buttons']).map { |button| button.to_h.stringify_keys }
  end

  def header_component(handle)
    return if header_format == 'NONE'
    return { type: 'HEADER', format: header_format, example: { header_handle: [handle] } } if media_header?

    component = { type: 'HEADER', format: 'TEXT', text: header_text }
    component[:example] = { header_text: [@form['header_example'].to_s.strip] } if header_text.match?(VARIABLE)
    component
  end

  def body_component
    component = { type: 'BODY', text: body }
    component[:example] = { body_text: [body_examples] } if body.match?(VARIABLE)
    component
  end

  def footer_component
    footer.present? ? { type: 'FOOTER', text: footer } : nil
  end

  def buttons_component
    buttons.any? ? { type: 'BUTTONS', buttons: buttons.map { |button| button_payload(button) } } : nil
  end

  def button_payload(button)
    case button['type']
    when 'URL' then url_button(button)
    when 'PHONE_NUMBER' then { type: 'PHONE_NUMBER', text: button['text'].to_s.strip, phone_number: button['phone_number'].to_s.strip }
    when 'COPY_CODE' then { type: 'COPY_CODE', example: button['code'].to_s.strip }
    else { type: 'QUICK_REPLY', text: button['text'].to_s.strip }
    end
  end

  def url_button(button)
    payload = { type: 'URL', text: button['text'].to_s.strip, url: button['url'].to_s.strip }
    payload[:example] = [button['url_example'].to_s.strip] if payload[:url].match?(VARIABLE)
    payload
  end

  def validate_texts!
    fail_with(:body_blank) if body.blank?
    fail_with(:body_size) if body.length > LIMITS[:body]
    fail_with(:footer_size) if footer.length > LIMITS[:footer]
    validate_header_text! if header_format == 'TEXT'
  end

  def validate_header_text!
    fail_with(:header_blank) if header_text.blank?
    fail_with(:header_size) if header_text.length > LIMITS[:header]
    fail_with(:header_variables) if header_text.scan(VARIABLE).length > 1
    fail_with(:examples) if header_text.match?(VARIABLE) && @form['header_example'].to_s.strip.blank?
  end

  # Variables numbered {{1}}, {{2}}… in order, not at the start or end, each with an example
  def validate_variables!(text, examples)
    numbers = text.scan(VARIABLE).flatten.map(&:to_i).uniq
    return if numbers.empty?

    fail_with(:variable_order) unless numbers.sort == (1..numbers.size).to_a
    fail_with(:variable_edges) if edge_variable?(text)
    fail_with(:examples) unless examples_complete?(examples, numbers.size)
  end

  def edge_variable?(text)
    text.start_with?('{{') || text.end_with?('}}')
  end

  def examples_complete?(examples, count)
    examples.size >= count && examples.first(count).none?(&:blank?)
  end

  def validate_buttons!
    fail_with(:buttons_count) if buttons.size > MAX_BUTTONS
    buttons.group_by { |button| button['type'] }.each do |type, list|
      fail_with(:button_type) unless BUTTON_TYPES.include?(type)
      fail_with(:buttons_count) if list.size > BUTTON_LIMITS[type]
    end
    buttons.each { |button| validate_button!(button) }
  end

  def validate_button!(button)
    return validate_code_button!(button) if button['type'] == 'COPY_CODE'

    fail_with(:button_text) unless button['text'].to_s.strip.length.between?(1, LIMITS[:button])
    fail_with(:button_url) if button['type'] == 'URL' && !button['url'].to_s.strip.match?(%r{\Ahttps?://\S+\z})
    fail_with(:button_phone) if button['type'] == 'PHONE_NUMBER' && !button['phone_number'].to_s.strip.match?(/\A\+?\d{10,15}\z/)
  end

  def validate_code_button!(button)
    fail_with(:button_code) unless button['code'].to_s.strip.length.between?(1, LIMITS[:code])
  end

  def fail_with(key)
    raise Error, I18n.t("message_templates.errors.#{key}")
  end
end
