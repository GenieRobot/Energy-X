require "test_helper"

class EnergyX::PrngTest < ActiveSupport::TestCase
  test "seed 20261128 gives the vector values" do
    expected = JSON.parse(Rails.root.join("docs/validation/vectors.json").read).dig("prng", "first5_uint32")
    prng = EnergyX::Prng.new(20_261_128)
    assert_equal expected, Array.new(5) { prng.next_uint32 }
  end

  test "rand is uint32 over 2^32 and state resumes the sequence" do
    a = EnergyX::Prng.new(20_261_128)
    assert_in_delta 4_134_877_445 / 4_294_967_296.0, a.rand, 0
    b = EnergyX::Prng.new(a.state)
    assert_equal a.next_uint32, b.next_uint32
  end
end
