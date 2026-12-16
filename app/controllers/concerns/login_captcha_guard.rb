# "Sou humano" on the password login: with the hCaptcha keys set (HCAPTCHA_SITE_KEY and
# HCAPTCHA_SERVER_KEY), the first password step needs a solved captcha; without them the
# login works as before. Only the secret key, with no site key, would lock everyone out (the
# login page shows the box only with the site key), so the guard asks for the site key here and
# ChatwootCaptcha lets every login through while the secret key is blank. The MFA and SSO steps that follow don't ask again. hCaptcha checks
# a token only once, so a verified token is remembered for a few minutes: the session-limit
# retry of the same login sends it again.
module LoginCaptchaGuard
  VERIFIED_FOR = 5.minutes

  private

  def login_captcha_failed?
    return false if login_captcha_verified?

    log_access(success: false, failure_reason: 'captcha')
    render_error(:unauthorized, I18n.t('devise_token_auth.sessions.captcha_failed'), error_code: 'captcha_failed')
    true
  end

  def login_captcha_verified?
    return true if GlobalConfig.get_value('HCAPTCHA_SITE_KEY').blank?

    token = params[:h_captcha_client_response].to_s
    cache_key = "login_captcha_verified:#{Digest::SHA256.hexdigest(token)}"
    return true if token.present? && Rails.cache.read(cache_key)
    return false unless ChatwootCaptcha.new(token).valid?

    Rails.cache.write(cache_key, true, expires_in: VERIFIED_FOR) if token.present?
    true
  end
end
