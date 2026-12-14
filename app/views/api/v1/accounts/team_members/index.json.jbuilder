json.array! @team_members do |team_member|
  json.partial! 'api/v1/models/agent', formats: [:json], resource: team_member.user
  json.receives_auto_assignment team_member.receives_auto_assignment
  json.distribution_weight team_member.distribution_weight
  json.assignment_limit team_member.assignment_limit
  json.supervisor team_member.supervisor
end
