# JSON Schema helpers for the assistant tools' parameters
module Assistant::Tools::Schema
  module_function

  def object(properties = {}, required: [])
    { type: 'object', properties: properties, required: required }
  end

  def string(description, enum: nil)
    { type: 'string', description: description, enum: enum }.compact
  end

  def integer(description)
    { type: 'integer', description: description }
  end
end
