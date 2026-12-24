# Be sure to restart your server when you modify this file.

# Configure sensitive parameters which will be filtered from the log file.
Rails.application.config.filter_parameters += [
  :password, :secret, :_key, :auth, :crypt, :salt, :certificate, :otp, :access, :private, :protected, :ssn,
  :install_url, :otp_secret, :otp_code, :backup_code, :mfa_token, :otp_backup_codes
]

# Canned response `files` are signed blob ids, which open the file without a session.
Rails.application.config.filter_parameters += [/\Afiles\z/]

# Regex to filter all occurrences of 'token' in keys except for 'website_token'
filter_regex = /\A(?!.*\bwebsite_token\b).*token/i

# Apply the regex for filtering
Rails.application.config.filter_parameters += [filter_regex]

# KzChat: the keys of the WhatsApp engines (Evolution API "apikey") and the text of customer
# messages in their webhooks and in our own API (exact key names, so nothing else is hidden)
Rails.application.config.filter_parameters += [/\Aapikey\z/i, /\A(text|caption|conversation|content|base64|message)\z/i]
# ...and who the customer is: name and number, also as WhatsApp addresses (JIDs)
Rails.application.config.filter_parameters += [
  /\A(push_?name|phone|phone_number|remotejid|remotejidalt|senderpn|chat|senderalt|recipientalt|participant)\z/i,
  # the official API (Meta): the customer's number and profile with their name
  /\A(from|to|wa_id|recipient_id|profile)\z/i,
  # a contact's WhatsApp number edited on the dashboard
  /\Awhatsapp\z/i,
  # the contracts (ZapSign): documents and the answers of the contract's fields
  /\A(cpf|cnpj|answers|signer_name)\z/i,
  # ...the ZapSign webhook: who signed (name, e-mail, IP, location) and the links that open
  # the contract and the signature
  /\A(signers|signer_who_signed|signed_file|original_file|sign_url|email|ip|geo_latitude|geo_longitude)\z/i,
  # ...and the KzSign page: the drawn or typed signature, the code, where the
  # customer was and why they refused (or a contract was canceled), and the access code of the
  # signed PDF's QR Code
  /\A(signature|typed_name|code|location|reason|_secretCode)\z/i,
  # the phone system (VoIP) events: caller and connected line, number and name
  /\A(caller_?id_?(num|name)|connected_?line_?(num|name))\z/i
]
