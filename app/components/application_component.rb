# Base for every Energy X component: the display rules of the snapshot contract.
class ApplicationComponent < ViewComponent::Base
  MINUS = "−".freeze
  MODE_BADGES = { "live" => "LIVE SANDBOX", "simulated" => "SIMULATED" }.freeze

  # Wh → MWh, two decimals.
  def mwh(wh)
    two_decimals(wh, 1_000_000)
  end

  # Wh per 15-minute step → MW, two decimals.
  def mw(wh_per_step)
    two_decimals(wh_per_step * 4, 1_000_000)
  end

  # Wh → kWh, rounded, thousands separator.
  def kwh(wh)
    signed(rounded_div(wh, 1000)) { |n| delimit(n) }
  end

  # Cents → whole euros, "€" and thousands separator, "−" for negatives.
  def eur(cents)
    signed(rounded_div(cents, 100)) { |n| "€#{delimit(n)}" }
  end

  def mode_badge(mode)
    MODE_BADGES.fetch(mode.to_s)
  end

  private

  # Integer division rounding half away from zero.
  def rounded_div(value, divisor)
    quotient = (value.abs * 2 + divisor) / (divisor * 2)
    value.negative? ? -quotient : quotient
  end

  def two_decimals(value, unit)
    hundredths = rounded_div(value, unit / 100)
    signed(hundredths) { |n| format("%d.%02d", n / 100, n % 100) }
  end

  def signed(value)
    value.negative? ? "#{MINUS}#{yield(-value)}" : yield(value)
  end

  def delimit(number)
    number.to_s.reverse.scan(/\d{1,3}/).join(",").reverse
  end
end
