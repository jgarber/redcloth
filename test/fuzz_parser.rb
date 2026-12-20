require 'redcloth'
require 'yaml'

engine = ARGV.fetch(0)
abort "Expected #{engine}, loaded #{RedCloth::EXTENSION_LANGUAGE}" unless RedCloth::EXTENSION_LANGUAGE == engine

if engine == 'Ruby'
  require 'redcloth_inline'
  require 'redcloth_attributes'
end

# Include the filtering fixtures and the parser boundaries covered by the security specs.
seeds = %w[filter_html sanitize_html].flat_map do |fixture|
  file = File.expand_path("../spec/fixtures/#{fixture}.yml", __dir__)
  YAML.load_stream(File.read(file)).filter_map { |example| example && example['in'] }
end
seeds.concat([
  '', "\0", "p. café",
  '<pre><code title="x">1 < 2</code></pre>',
  '==<script>example</script>==',
  '!javascript:x(<img src=x>)!',
  '[!example.test/x(<img src=x>)!:javascript:x]',
  "<a href='javascript:x//\nhttp:x'>example</a>",
  '<a href=https://example.test/?a=b&c=d>example</a>',
  '<notextile><<unknown>img src=x></notextile>',
  'p. ' + '<notextile> ' * 16,
  'p. ' + '<script ' * 16 + '</script>',
  'p. ' + '[@ ' * 16,
  '<a ' * 16,
  "|_. heading|value|\n|\\2. text|",
  "# one\n## nested\n\nbc. @code@\n\n[alias]https://example.test"
])

# Replay a reported input with the same FUZZ_SEED and FUZZ_CASE.
seed = Integer(ENV.fetch('FUZZ_SEED', '104729'))
random = Random.new(seed)
fragments = ['', "\0", "\r\n", "\t", 'é', '<', '>', '"', "'", '==', '@]', '[!', '</script>',
             'javascript:', '&quot;', '%00', '|', '(', ')', ':', ']', '*']
mutations = Array.new(500) do
  input = seeds.sample(random: random).dup
  random.rand(1..4).times do
    offset = random.rand(0..input.length)
    length = random.rand(0..[4, input.length - offset].min)
    input[offset, length] = fragments.sample(random: random)
  end
  input
end

modes = [[], [:filter_html], [:sanitize_html], [:filter_html, :sanitize_html]]
modes += modes.map { |options| options + [:lite_mode] }
last_case = ENV['FUZZ_LAST_CASE']
selected_case = Integer(ENV['FUZZ_CASE']) if ENV['FUZZ_CASE']

runs = 0
(seeds + mutations).uniq.each_with_index do |input, index|
  next if selected_case && selected_case != index

  modes.each do |options|
    diagnostic = "#{engine} seed=#{seed} case=#{index} options=#{options.inspect}\n#{input.dump}"
    File.write(last_case, diagnostic + "\n") if last_case
    output = RedCloth.new(input, options).to_html
    abort "#{diagnostic}\nExpected a String, got #{output.class}" unless output.is_a?(String)
    runs += 1
  rescue StandardError
    warn diagnostic
    raise
  end
end
abort "No inputs matched FUZZ_CASE=#{selected_case}" if runs.zero?
puts "#{engine} scanner rendered #{runs} cases with seed #{seed}"
