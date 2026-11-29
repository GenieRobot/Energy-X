module EnergyX
  # mulberry32 over a 32-bit state. The state advances by a fixed odd constant,
  # so it can be stored in runs.state and resumed.
  class Prng
    MASK = 0xFFFFFFFF
    INCREMENT = 0x6D2B79F5
    SEED = 20_261_128

    attr_reader :state

    def initialize(state = SEED)
      @state = state & MASK
    end

    def next_uint32
      @state = (@state + INCREMENT) & MASK
      t = @state
      t = ((t ^ (t >> 15)) * (t | 1)) & MASK
      t ^= (t + (((t ^ (t >> 7)) * (t | 61)) & MASK)) & MASK
      (t ^ (t >> 14)) & MASK
    end

    # Float in [0, 1).
    def rand
      next_uint32 / 4_294_967_296.0
    end
  end
end
