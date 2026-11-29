require "test_helper"

class EnergyX::IncomeTest < ActiveSupport::TestCase
  VECTOR = JSON.parse(File.read(Rails.root.join("docs/validation/vectors.json")))["v6_income"]

  test "matches the v6 income vector exactly" do
    input = VECTOR["input"].symbolize_keys
    expected = VECTOR["output"].symbolize_keys

    assert_equal expected, EnergyX::Income.call(**input)
  end

  test "zero revenue and zero container steps give all zeros" do
    result = EnergyX::Income.call(revenue_ueur: 0, container_steps: 0, units: 0, eleni_tokens: 250)

    assert result.values.all?(&:zero?), result.inspect
  end

  test "zero units give a zero Eleni share" do
    result = EnergyX::Income.call(revenue_ueur: 1_759_378_776, container_steps: 288, units: 0, eleni_tokens: 250)

    assert_equal 0, result[:eleni_cents]
    assert_equal 14074, result[:share_cents]
  end

  test "below the hurdle the Energy X share is zero" do
    result = EnergyX::Income.call(revenue_ueur: 1_000_000_000, container_steps: 288, units: 1, eleni_tokens: 250)

    assert result[:revenue_cents] > 0
    assert_equal 0, result[:share_cents]
    assert_equal result[:revenue_cents] - result[:om_cents] - result[:insurance_cents] - result[:eol_cents] -
      result[:park_cents] - result[:mgmt_cents], result[:investors_cents]
  end

  test "above the hurdle the Energy X share is capped at 8 percent of revenue" do
    uncapped = EnergyX::Income.call(revenue_ueur: 1_759_378_776, container_steps: 288, units: 1, eleni_tokens: 250)
    assert_equal 14074, uncapped[:share_cents]
    assert_equal 1_759_378_776 / 10_000 * 8 / 100, uncapped[:share_cents]

    # Just above the hurdle: the share is the excess over the hurdle, not 8 percent.
    just_above = EnergyX::Income.call(revenue_ueur: 1_200_000_000, container_steps: 288, units: 1, eleni_tokens: 250)
    assert_equal 4923, just_above[:share_cents]
    assert_equal 65_953, just_above[:investors_cents]
  end
end
