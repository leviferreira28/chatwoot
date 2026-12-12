# Brazil's national holidays of a year (Law 662/1949 and later laws): the fixed dates and
# Good Friday, which follows Easter. Carnival and Corpus Christi are optional days, not
# national holidays, so the account adds them by hand when it closes.
class Holidays::BrazilNationalCalendar
  FIXED = [
    [1, 1, 'Confraternização Universal'],
    [4, 21, 'Tiradentes'],
    [5, 1, 'Dia do Trabalho'],
    [9, 7, 'Independência do Brasil'],
    [10, 12, 'Nossa Senhora Aparecida'],
    [11, 2, 'Finados'],
    [11, 15, 'Proclamação da República'],
    [11, 20, 'Dia Nacional de Zumbi e da Consciência Negra'],
    [12, 25, 'Natal']
  ].freeze
  GOOD_FRIDAY = 'Paixão de Cristo'.freeze

  def self.for(year)
    fixed = FIXED.map { |month, day, name| { name: name, date: Date.new(year, month, day) } }
    (fixed + [{ name: GOOD_FRIDAY, date: easter(year) - 2 }]).sort_by { |holiday| holiday[:date] }
  end

  # Anonymous Gregorian algorithm (Meeus/Jones/Butcher)
  def self.easter(year)
    a = year % 19
    b, c = year.divmod(100)
    d, e = b.divmod(4)
    g = ((8 * b) + 13) / 25
    h = ((19 * a) + b - d - g + 15) % 30
    i, k = c.divmod(4)
    l = (32 + (2 * e) + (2 * i) - h - k) % 7
    m = (a + (11 * h) + (19 * l)) / 433
    month = (h + l - (7 * m) + 90) / 25
    day = (h + l - (7 * m) + (33 * month) + 19) % 32
    Date.new(year, month, day)
  end
end
