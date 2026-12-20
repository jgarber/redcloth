require 'digest'
require 'json'
require 'net/http'
require 'rbconfig'
require 'rubygems/package'
require 'tmpdir'

mode, directory = ARGV
abort 'Usage: release_gems.rb check|publish DIRECTORY' unless %w[check publish].include?(mode) && directory

gem_name = 'RedCloth'
platforms = %w[ruby arm64-darwin x86_64-linux-gnu x64-mingw-ucrt java]
files = Dir.glob('*.gem', base: directory).sort.map { |name| File.join(directory, name) }
packages = files.map { |file| [file, Gem::Package.new(file).spec] }
versions = packages.map { |_, spec| spec.version.to_s }.uniq

unless versions.size == 1 && packages.map { |_, spec| spec.platform.to_s }.sort == platforms.sort &&
    packages.all? { |file, spec| spec.name == gem_name && File.basename(file) == "#{spec.full_name}.gem" }
  abort "Expected one #{gem_name} gem per platform (#{platforms.join(', ')}) at the same version"
end

version = versions.first
if ENV['GITHUB_REF_TYPE'] == 'tag' || mode == 'publish'
  abort "Expected release tag v#{version}" unless ENV['GITHUB_REF_NAME'] == "v#{version}"
end

puts "Verified #{gem_name} #{version} artifacts for #{platforms.join(', ')}"
exit if mode == 'check'

host = 'https://rubygems.org'
uri = URI("#{host}/api/v1/versions/#{gem_name}.json")
response = Net::HTTP.start(uri.host, uri.port, use_ssl: true, open_timeout: 10, read_timeout: 20) do |http|
  http.get(uri.request_uri, 'Cache-Control' => 'no-cache')
end
abort "Could not check existing RubyGems versions (HTTP #{response.code})" unless response.is_a?(Net::HTTPSuccess)

published = JSON.parse(response.body).select { |entry| entry.fetch('number') == version }
published_sha = published.to_h { |entry| [entry.fetch('platform'), entry.fetch('sha')] }

# Reject conflicts before uploading anything, and allow a partial release to resume with the same artifacts.
pending = packages.reject do |file, spec|
  platform = spec.platform.to_s
  next false unless published_sha.key?(platform)

  unless Digest::SHA256.file(file).hexdigest == published_sha.fetch(platform)
    abort "RubyGems already has different bytes for #{spec.full_name}"
  end
  puts "Already published #{spec.full_name}"
  true
end

# Create every pending attestation before uploading so a signing failure stops the release.
Dir.mktmpdir('redcloth-attestations') do |attestation_dir|
  signed_packages = pending.map do |file, _|
    attestation = File.join(attestation_dir, "#{File.basename(file)}.sigstore.json")
    system(RbConfig.ruby, '-S', 'gem', 'exec', '--version', '0.2.3', 'sigstore-cli',
           'sign', file, '--bundle', attestation, exception: true)
    [file, attestation]
  end

  signed_packages.each do |file, attestation|
    system(RbConfig.ruby, '-S', 'gem', 'push', '--host', host,
           '--attestation', attestation, file, exception: true)
  end
end
