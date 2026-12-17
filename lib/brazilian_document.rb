# CPF (11 digits) or CNPJ (14 digits) with valid check digits, as typed in the sign-up
module BrazilianDocument
  CPF_WEIGHTS = [(2..10).to_a.reverse, (2..11).to_a.reverse].freeze
  CNPJ_WEIGHTS = [[5, 4, 3, 2, 9, 8, 7, 6, 5, 4, 3, 2], [6, 5, 4, 3, 2, 9, 8, 7, 6, 5, 4, 3, 2]].freeze

  def self.digits(value)
    value.to_s.gsub(/\D/, '')
  end

  def self.valid?(value)
    number = digits(value)
    return false if number.chars.uniq.size == 1

    case number.size
    when 11 then check_digits_match?(number, CPF_WEIGHTS)
    when 14 then check_digits_match?(number, CNPJ_WEIGHTS)
    else false
    end
  end

  def self.check_digits_match?(number, weights)
    numbers = number.chars.map(&:to_i)
    weights.each_with_index.all? do |weight, index|
      base_size = numbers.size - 2 + index
      sum = numbers.first(base_size).zip(weight).sum { |digit, factor| digit * factor }
      remainder = sum % 11
      expected = remainder < 2 ? 0 : 11 - remainder
      numbers[base_size] == expected
    end
  end
end
