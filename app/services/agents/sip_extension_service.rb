# The softphone extension (SIP login and password) an administrator sets when adding or editing
# an agent, also from the agents spreadsheet. It is the same login the agent can set in Perfil ›
# Telefone. A blank login removes it; a blank password keeps the saved one. check! refuses an
# invalid one before the agent is created, so no agent is left half made.
class Agents::SipExtensionService
  pattr_initialize [:account!, :username, :password]

  def check!
    credential = AgentSipCredential.new(account: account, sip_username: username.to_s.strip, sip_password: password)
    credential.validate
    # The agent doesn't exist yet: only the login and the password are checked here
    %i[user user_id].each { |attribute| credential.errors.delete(attribute) }
    raise ActiveRecord::RecordInvalid, credential if credential.errors.any?
  end

  def assign!(user)
    credential = AgentSipCredential.find_or_initialize_by(account: account, user: user)
    return credential.destroy! if username.blank?

    attributes = { sip_username: username.strip }
    attributes[:sip_password] = password if password.present?
    credential.update!(attributes)
  end
end
