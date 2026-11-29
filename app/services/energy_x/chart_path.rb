module EnergyX
  # SVG path strings for the 24-hour charts. Rows are the snapshot history rows
  # (string keys); every series is a lambda over one row.
  class ChartPath
    WIDTH = 404
    POINTS = 95

    def initialize(rows, height:, max:)
      @rows = rows
      @height = height
      @max = max
    end

    def area(lower, upper)
      return "" if @rows.empty? || upper.nil?

      forward = @rows.each_with_index.map { |row, i| "L#{x(i)} #{y(upper.call(row))}" }
      back = (@rows.size - 1).downto(0).map { |i| "L#{x(i)} #{y(lower.call(@rows[i]))}" }
      "M#{x(0)} #{y(upper.call(@rows.first))}#{forward.join}#{back.join}Z"
    end

    def line(fn)
      @rows.each_with_index.map { |row, i| "#{i.zero? ? 'M' : 'L'}#{x(i)} #{y(fn.call(row))}" }.join
    end

    def hline(value)
      "M0 #{y(value)}H#{WIDTH}"
    end

    def grid
      "M0 #{format('%g', @height - 0.5)}H#{WIDTH}M0 #{format('%.1f', @height / 2.0)}H#{WIDTH}"
    end

    private

    def x(index)
      format("%.1f", index * WIDTH / POINTS.to_f)
    end

    def y(value)
      format("%.1f", @height - 1 - [value, @max].min.to_f / @max * (@height - 4))
    end
  end
end
