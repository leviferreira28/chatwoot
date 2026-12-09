json.payload do
  json.array! @team_holidays do |team_holiday|
    json.partial! 'api/v1/models/team_holiday', formats: [:json], resource: team_holiday
  end
end
