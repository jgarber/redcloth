module RenderingPerformance
  INPUT_MULTIPLIER = 4
  MAX_TIME_RATIO = 10

  CLOCK = begin
    # Use the high-resolution monotonic timer on Windows even if CPU time is available.
    clock = if RUBY_PLATFORM =~ /mswin|mingw/
      Process::CLOCK_MONOTONIC
    else
      Process::CLOCK_PROCESS_CPUTIME_ID
    end
    Process.clock_gettime(clock)
    clock
  rescue NameError, SystemCallError, NotImplementedError
    Process::CLOCK_MONOTONIC
  end

  def expect_rendering_to_scale(options = [])
    small_input = yield(1)
    large_input = yield(INPUT_MULTIPLIER)
    render = ->(input) { RedCloth.new(input, options).to_html }

    render.call(small_input)
    output = render.call(large_input)

    # Batch fast renders so a clock tick or single allocation does not drive the ratio.
    iterations = 1
    while iterations < 128 && rendering_time(small_input, iterations, render) < 0.002
      iterations *= 2
    end

    ratios = 3.times.map do |sample|
      if sample.odd?
        large_time = rendering_time(large_input, iterations, render)
        small_time = rendering_time(small_input, iterations, render)
      else
        small_time = rendering_time(small_input, iterations, render)
        large_time = rendering_time(large_input, iterations, render)
      end
      large_time / small_time
    end

    # Quadrupling the input takes about 4x for a linear scan and 16x for a quadratic scan.
    expect(ratios.sort[1]).to be < MAX_TIME_RATIO
    [large_input, output]
  end

  private

  def rendering_time(input, iterations, render)
    start = Process.clock_gettime(CLOCK)
    iterations.times { render.call(input) }
    Process.clock_gettime(CLOCK) - start
  end
end
