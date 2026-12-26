# A birth date as customers type it: 26/01/87, 26 01 87, 26-01-1987, 260187, 26011987 (or
# 1987-01-26). A
# two-digit year is the last century unless that would be a future date (05 => 2005). Gives
# nil for anything that is not a real date.
class AgentTools::BirthDate
  def self.parse(text)
    day, month, year = parts(text.to_s.strip)
    return if year.nil?

    year = full_year(year)
    Date.new(year, month.to_i, day.to_i)
  rescue Date::Error
    nil
  end

  def self.parts(text)
    numbers = text.scan(/\d+/)
    return numbers.first(3).reverse if numbers.size >= 3 && numbers.first.length == 4
    return numbers.first(3) if numbers.size >= 3
    return unless text.match?(/\A\d{6}(\d{2})?\z/)

    [text[0, 2], text[2, 2], text[4..]]
  end

  def self.full_year(year)
    return year.to_i if year.length == 4

    century = year.to_i > Time.zone.today.year % 100 ? 1900 : 2000
    century + year.to_i
  end
  private_class_method :parts, :full_year
end
