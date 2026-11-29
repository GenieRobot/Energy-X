module Phone
  class LogComponent < ApplicationComponent
    def initialize(line1:, line2:, ok:)
      super()
      @line1 = line1
      @line2 = line2
      @ok = ok
    end

    def color
      @ok ? "#7FE3DD" : "#FFB59E"
    end
  end
end
