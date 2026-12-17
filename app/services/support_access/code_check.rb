# The Super Admin's two-factor code (or a recovery code) for "Acessar como suporte", with the
# same limit of failed tries as the panel's sign-in
class SupportAccess::CodeCheck
  MAX_FAILED_ATTEMPTS = 5
  FAILED_ATTEMPTS_WINDOW = 15.minutes

  pattr_initialize [:super_admin!, :code]

  def valid?
    return false if code.blank? || attempts_exhausted?

    otp_code, backup_code = normalized_code.match?(/\A\d{6}\z/) ? [normalized_code, nil] : [nil, normalized_code.upcase]
    return true if Mfa::AuthenticationService.new(user: super_admin, otp_code: otp_code, backup_code: backup_code).authenticate

    count_failure
    false
  end

  private

  def normalized_code
    code.to_s.strip
  end

  def attempts_key
    format(Redis::RedisKeys::SUPER_ADMIN_MFA_FAILED_ATTEMPTS, user_id: super_admin.id)
  end

  def attempts_exhausted?
    Redis::Alfred.get(attempts_key).to_i >= MAX_FAILED_ATTEMPTS
  end

  def count_failure
    Redis::Alfred.incr(attempts_key).tap { |attempts| Redis::Alfred.expire(attempts_key, FAILED_ATTEMPTS_WINDOW) if attempts == 1 }
  end
end
