# Brazilian mobiles of area codes 31 and up are WhatsApp accounts without the ninth digit
# (+55 75 9xxxx-xxxx is 557592511474 on WhatsApp). With the account's filter on, a number
# typed with it is saved the way WhatsApp knows it. Phone calls keep using the nine.
class Whatsapp::PhoneFormat
  BRAZIL = '55'.freeze
  FIRST_AREA_WITHOUT_NINTH = 31

  pattr_initialize [:account!, :phone!]

  def for_whatsapp
    return phone unless account.whatsapp_strip_ninth_digit == true

    digits = phone.delete('^0-9')
    return phone unless digits.length == 13 && digits.start_with?(BRAZIL)

    area = digits[2, 2].to_i
    return phone unless area >= FIRST_AREA_WITHOUT_NINTH && digits[4] == '9'

    "+#{digits[0, 4]}#{digits[5..]}"
  end
end
