module EnergyX
  # Read-only wrapper around the string-keyed snapshot Hash (snapshot contract).
  # Keys may be given as strings or symbols; Integer keys index arrays.
  class Snapshot
    attr_reader :to_h

    def initialize(hash)
      @to_h = hash
    end

    def [](key)
      @to_h[normalize(key)]
    end

    def dig(*keys)
      @to_h.dig(*keys.map { |key| normalize(key) })
    end

    private

    def normalize(key)
      key.is_a?(Symbol) ? key.to_s : key
    end
  end
end
