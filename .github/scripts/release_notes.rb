version = ARGV[0]
abort 'Usage: release_notes.rb VERSION' unless version
heading = /\A={2,}\s+#{Regexp.escape(version)}(?:\s+\/.*)?\z/
lines = File.readlines('CHANGELOG.rdoc', chomp: true)
index = lines.index { |line| heading.match?(line.strip) }
abort "No CHANGELOG.rdoc section for #{version}" unless index

category_heading = /\A===[ \t]+(Added|Changed|Deprecated|Removed|Fixed|Security)\z/
notes = lines.drop(index + 1)
  .take_while { |line| !line.match?(/\A={2,}[ \t]/) || category_heading.match?(line) }
  .map { |line| line.sub(category_heading, '### \1') }
  .join("\n").strip
abort "Empty CHANGELOG.rdoc section for #{version}" if notes.empty?

puts notes.gsub(/<tt>(.*?)<\/tt>/) { "`#{Regexp.last_match(1).gsub('\\<', '<')}`" }
puts
puts "[Install RedCloth #{version} from RubyGems.org](https://rubygems.org/gems/RedCloth/versions/#{version})"
