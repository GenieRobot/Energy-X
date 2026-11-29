class CitySlideComponent < ApplicationComponent
  YEAR_EUR_PER_MWH = 183

  def initialize(snapshot:)
    @snapshot = snapshot
  end

  private

  attr_reader :snapshot

  def city_value(key)
    snapshot.dig("city", key)
  end

  def lights_on_pct = city_value("lights_on_pct")

  def load_kw = (city_value("load_w").to_f / 1000).round

  def saved_today_kwh = kwh(city_value("saved_today_wh"))

  def year_mwh = (city_value("year_saved_wh").to_f / 1_000_000).round

  def year_eur = eur(city_value("year_saved_cents"))

  def year_co2_t = (city_value("year_co2_kg").to_f / 1000).round

  def nokia = snapshot.dig("api", "nokia")

  def nokia_stale? = nokia["stale"] == true
end
