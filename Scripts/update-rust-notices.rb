#!/usr/bin/env ruby
# frozen_string_literal: true

require "digest"
require "json"
require "open3"

ROOT = File.expand_path("..", __dir__)
MANIFEST = File.join(ROOT, "Vendor", "BraveAdblock", "Cargo.toml")
OUTPUT = File.join(ROOT, "HeliumApp", "Resources", "ThirdPartyNotices.txt")

stdout, stderr, status = Open3.capture3(
  "cargo", "metadata", "--manifest-path", MANIFEST,
  "--format-version", "1", "--locked"
)
raise "cargo metadata failed: #{stderr}" unless status.success?

packages = JSON.parse(stdout).fetch("packages")
  .reject { |package| package.fetch("name") == "helium-brave-adblock" }
  .sort_by { |package| [package.fetch("name").downcase, package.fetch("version")] }

package_by_name = packages.to_h { |package| [package.fetch("name"), package] }
canonical_sources = {
  "Apache-2.0" => ["arrayvec", "LICENSE-APACHE"],
  "MIT" => ["arrayvec", "LICENSE-MIT"],
  "MPL-2.0" => ["adblock", "LICENSE"],
  "Unicode-3.0" => ["icu_collections", "LICENSE"],
  "Unlicense" => ["aho-corasick", "COPYING"]
}
canonical_texts = canonical_sources.transform_values do |package_name, filename|
  package = package_by_name.fetch(package_name)
  File.binread(File.join(File.dirname(package.fetch("manifest_path")), filename))
    .force_encoding(Encoding::UTF_8).scrub
end

license_groups = Hash.new { |hash, key| hash[key] = { "content" => nil, "uses" => [] } }
packages.each do |package|
  directory = File.dirname(package.fetch("manifest_path"))
  files = Dir.children(directory).select do |filename|
    filename.match?(/\A(?:licen[cs]e|copying|notice|unlicense)/i) && File.file?(File.join(directory, filename))
  end.sort
  if files.empty?
    identifiers = canonical_texts.keys.select { |identifier| package.fetch("license", "").include?(identifier) }
    raise "No license text found for #{package.fetch("name")}" if identifiers.empty?

    identifiers.each do |identifier|
      content = canonical_texts.fetch(identifier)
      digest = Digest::SHA256.hexdigest(content)
      license_groups[digest]["content"] ||= content
      license_groups[digest]["uses"] << "#{package.fetch("name")} #{package.fetch("version")} (canonical #{identifier} text)"
    end
    next
  end

  files.each do |filename|
    content = File.binread(File.join(directory, filename)).force_encoding(Encoding::UTF_8).scrub
    digest = Digest::SHA256.hexdigest(content)
    license_groups[digest]["content"] ||= content
    license_groups[digest]["uses"] << "#{package.fetch("name")} #{package.fetch("version")} (#{filename})"
  end
end

output = String.new
output << "HELIUM THIRD-PARTY NOTICES\n"
output << "==========================\n\n"
output << File.read(File.join(ROOT, "NOTICE.md"))
output << "\n\nThe Helium application and its C ABI wrapper are distributed under GPL-3.0-only; "
output << "the complete project license and corresponding source are in the public repository.\n\n"
output << "Rust dependency inventory\n"
output << "-------------------------\n\n"
packages.each do |package|
  source = package["repository"] || package["homepage"] || "https://crates.io/crates/#{package.fetch("name")}/#{package.fetch("version")}"
  output << "- #{package.fetch("name")} #{package.fetch("version")} — #{package["license"] || "license in source"} — #{source}\n"
end

output << "\nBundled filter data\n"
output << "-------------------\n\n"
output << "The exact URL, revision or mirror hash, checksum, and license for every bundled "
output << "filter input is recorded in BraveFilters/manifest.json. EasyList Cookie and "
output << "Fanboy Mobile Notifications are attributed to the EasyList/Fanboy contributors "
output << "under CC BY 3.0 (https://creativecommons.org/licenses/by/3.0/). Other EasyList, "
output << "uBlock Origin, Brave, and URLhaus terms are recorded in that manifest and in the "
output << "preserved headers of the bundled filter files.\n"

output << "\nDependency license and notice texts\n"
output << "-----------------------------------\n"
license_groups.sort_by { |digest, _| digest }.each do |digest, group|
  output << "\nApplies to: #{group.fetch("uses").sort.join(", ")}\n"
  output << "SHA-256 of this notice text: #{digest}\n\n"
  output << group.fetch("content")
  output << "\n" unless output.end_with?("\n")
end

File.write(OUTPUT, output)
warn "Wrote #{OUTPUT} (#{output.bytesize} bytes; #{packages.length} Rust packages)"
