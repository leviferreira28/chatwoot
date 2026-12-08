json.payload do
  json.array! @pause_reasons do |pause_reason|
    json.partial! 'api/v1/models/pause_reason', formats: [:json], resource: pause_reason
  end
end
