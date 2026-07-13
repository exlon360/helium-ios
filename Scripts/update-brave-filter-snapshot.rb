#!/usr/bin/env ruby
# frozen_string_literal: true

require "digest"
require "fileutils"
require "json"
require "net/http"
require "set"
require "uri"

CATALOG_REVISION = "da7887026943b13dc1db9b56c08cf4d4a7142b70"
MIRROR_REVISION = "46634bc6513a6902e2199383328c939c0d83cc5b"

# uBO preprocessing values for an iPhone/iPad WebKit content blocker. This
# prevents mutually exclusive Chromium/Firefox/HTML-filtering branches from
# being fed to Apple's converter while retaining mobile and Safari rules.
PREPROCESS_ENVIRONMENT = {
  "cap_html_filtering" => false,
  "cap_ipaddress" => true,
  "env_chromium" => false,
  "env_firefox" => false,
  "env_mobile" => true,
  "env_mv3" => false,
  "env_safari" => true,
  "ext_ubol" => false
}.freeze

# These active relative includes are not entries in Brave's mirror. Pin them
# to the upstream commits current when the mirror snapshot was produced.
PINNED_INCLUDES = {
  "https://raw.githubusercontent.com/uBlockOrigin/uAssets/master/filters/filters-mobile.txt" => {
    "title" => "uBlock Origin mobile filters",
    "pinned_revision" => "ff192ff6ff81872f311a48ac0867f57f4c9c44c4",
    "pinned_url" => "https://raw.githubusercontent.com/uBlockOrigin/uAssets/ff192ff6ff81872f311a48ac0867f57f4c9c44c4/filters/filters-mobile.txt",
    "license" => "GPL-3.0"
  },
  "https://secure.fanboy.co.nz/easylist_cookie_specific_uBO.txt" => {
    "title" => "EasyList Cookie uBO-specific filters",
    "pinned_revision" => "7bb2c5a06f207cf8de9ad5e333b2fa1de2819ed2",
    "pinned_url" => "https://raw.githubusercontent.com/easylist/easylist/7bb2c5a06f207cf8de9ad5e333b2fa1de2819ed2/easylist_cookie/easylist_cookie_specific_uBO.txt",
    "license" => "CC-BY-3.0"
  }
}.freeze

COMPONENTS = {
  "default" => "brave-default-adblock.txt",
  "4D715457-307C-4383-8873-73A2FD263F71" => "brave-default-privacy.txt",
  "9F38E77A-64AA-4C5F-AF37-727CAE1266FF" => "brave-ios-specific.txt",
  "E99CBD02-FFD1-4651-9BDD-6A9ED7B87819" => "brave-first-party.txt",
  "AC023D22-AE88-4060-A978-4FEEEC4221693" => "brave-cookie-notices.txt",
  "2F3DCE16-A19A-493C-A88F-2E110FBD37D6" => "brave-mobile-promos.txt"
}.freeze

ROOT = File.expand_path("..", __dir__)
OUTPUT = File.join(ROOT, "HeliumApp", "Resources", "BraveFilters")
RAW_BASE = "https://raw.githubusercontent.com"
CATALOG_URL = "#{RAW_BASE}/brave/adblock-resources/#{CATALOG_REVISION}/filter_lists/list_catalog.json"
MIRROR_BASE = "#{RAW_BASE}/brave/adblock-lists-mirror/#{MIRROR_REVISION}/lists"

def download(url, redirects_remaining = 5)
  raise "Too many redirects for #{url}" if redirects_remaining.negative?

  uri = URI(url)
  response = Net::HTTP.get_response(uri)
  case response
  when Net::HTTPSuccess
    response.body
  when Net::HTTPRedirection
    download(URI.join(url, response.fetch("location")).to_s, redirects_remaining - 1)
  else
    raise "Download failed for #{url}: HTTP #{response.code}"
  end
end

def license_for(url, content)
  header = content.lines.first(80).join
  return "CC-BY-3.0" if header.match?(%r{creativecommons\.org/licenses/by/3\.0}i)
  return "CC-BY-SA-3.0" if header.match?(%r{creativecommons\.org/licenses/by-sa/3\.0}i)

  case url
  when /uBlockOrigin\/uAssets/
    "GPL-3.0"
  when /easylist|fanboy/i
    "GPL-3.0-or-later OR CC-BY-SA-3.0-or-later"
  when /brave\/adblock-lists/
    "MPL-2.0"
  when /urlhaus|malware-filter/
    "MIT"
  else
    "See upstream source"
  end
end

def preprocess(content, source_url)
  output = String.new(encoding: Encoding::UTF_8)
  includes = []
  stack = []
  active = true

  content.each_line do |line|
    if (match = line.match(/\A!#if\s+(!?)([a-z0-9_]+)\s*\z/i))
      variable = match[2]
      raise "Unknown filter preprocessor variable #{variable} in #{source_url}" unless PREPROCESS_ENVIRONMENT.key?(variable)

      condition = PREPROCESS_ENVIRONMENT.fetch(variable)
      condition = !condition if match[1] == "!"
      stack << { "parent_active" => active, "condition" => condition, "else_seen" => false }
      active &&= condition
    elsif line.match?(/\A!#else\s*\z/i)
      raise "Unexpected !#else in #{source_url}" if stack.empty?
      raise "Duplicate !#else in #{source_url}" if stack.last.fetch("else_seen")

      stack.last["else_seen"] = true
      active = stack.last.fetch("parent_active") && !stack.last.fetch("condition")
    elsif line.match?(/\A!#endif\s*\z/i)
      raise "Unexpected !#endif in #{source_url}" if stack.empty?

      active = stack.pop.fetch("parent_active")
    elsif (match = line.match(/\A!#include\s+(.+?)\s*\z/i))
      includes << URI.join(source_url, match[1]).to_s if active
    elsif active
      output << line
    end
  end

  raise "Unclosed !#if in #{source_url}" unless stack.empty?
  [output, includes.uniq]
end

catalog = JSON.parse(download(CATALOG_URL))
metadata_url = "#{MIRROR_BASE}/metadata.json"
mirror_metadata = JSON.parse(download(metadata_url))
hash_for_url = mirror_metadata.invert

FileUtils.mkdir_p(OUTPUT)
manifest_components = []

COMPONENTS.each do |uuid, filename|
  component = catalog.find { |entry| entry.fetch("uuid") == uuid }
  raise "Missing Brave component #{uuid}" unless component

  source_records = component.fetch("sources").map do |source|
    source_url = source.fetch("url")
    mirror_hash = hash_for_url[source_url]
    raise "Mirror has no pinned copy for #{source_url}" unless mirror_hash

    mirror_url = "#{MIRROR_BASE}/#{mirror_hash}.txt"
    content = download(mirror_url)
    processed, includes = preprocess(content.force_encoding(Encoding::UTF_8), source_url)
    {
      "title" => source.fetch("title", File.basename(URI(source_url).path)),
      "source_url" => source_url,
      "mirror_hash" => mirror_hash,
      "mirror_url" => mirror_url,
      "sha256" => Digest::SHA256.hexdigest(content),
      "processed_sha256" => Digest::SHA256.hexdigest(processed),
      "license" => license_for(source_url, content),
      "resolved_includes" => includes,
      "content" => processed
    }
  end

  known_urls = source_records.map { |record| record.fetch("source_url") }.to_set
  pending_includes = source_records.flat_map { |record| record.fetch("resolved_includes") }
  until pending_includes.empty?
    include_url = pending_includes.shift
    next if known_urls.include?(include_url)

    mirror_hash = hash_for_url[include_url]
    pinned = PINNED_INCLUDES[include_url]
    raise "No pinned source for active include #{include_url}" unless mirror_hash || pinned

    download_url = if mirror_hash
      "#{MIRROR_BASE}/#{mirror_hash}.txt"
    else
      pinned.fetch("pinned_url")
    end
    content = download(download_url)
    processed, nested_includes = preprocess(content.force_encoding(Encoding::UTF_8), include_url)
    record = {
      "title" => pinned&.fetch("title", nil) || File.basename(URI(include_url).path),
      "source_url" => include_url,
      "sha256" => Digest::SHA256.hexdigest(content),
      "processed_sha256" => Digest::SHA256.hexdigest(processed),
      "license" => pinned&.fetch("license", nil) || license_for(include_url, content),
      "resolved_include" => true,
      "resolved_includes" => nested_includes,
      "content" => processed
    }
    if mirror_hash
      record["mirror_hash"] = mirror_hash
      record["mirror_url"] = download_url
    else
      record["pinned_revision"] = pinned.fetch("pinned_revision")
      record["pinned_url"] = download_url
    end
    source_records << record
    known_urls << include_url
    pending_includes.concat(nested_includes)
  end

  combined = String.new(encoding: Encoding::UTF_8)
  combined << "! Helium pinned Brave filter component: #{component.fetch("title")}\n"
  combined << "! Brave catalog revision: #{CATALOG_REVISION}\n"
  combined << "! Brave mirror revision: #{MIRROR_REVISION}\n"
  combined << "! Preprocessed for mobile WebKit; active relative includes are pinned in manifest.json\n"
  source_records.each do |record|
    combined << "\n! ---- #{record.fetch("title")} ----\n"
    combined << "! Original source: #{record.fetch("source_url")}\n"
    combined << record.fetch("content").force_encoding(Encoding::UTF_8)
    combined << "\n" unless combined.end_with?("\n")
  end

  path = File.join(OUTPUT, filename)
  File.binwrite(path, combined)
  manifest_components << {
    "uuid" => uuid,
    "title" => component.fetch("title"),
    "filename" => filename,
    "sha256" => Digest::SHA256.hexdigest(combined),
    "bytes" => combined.bytesize,
    "sources" => source_records.map { |record| record.reject { |key, _| key == "content" } }
  }
  warn "Wrote #{path} (#{combined.bytesize} bytes)"
end

manifest = {
  "adblock_rust_version" => "0.12.5",
  "brave_core_revision" => "07d37f9ebbb777ce5c0c2f8c9d6e3b4827f1cff2",
  "catalog_revision" => CATALOG_REVISION,
  "catalog_url" => CATALOG_URL,
  "mirror_revision" => MIRROR_REVISION,
  "metadata_url" => metadata_url,
  "preprocess_environment" => PREPROCESS_ENVIRONMENT,
  "components" => manifest_components
}
File.write(File.join(OUTPUT, "manifest.json"), JSON.pretty_generate(manifest) + "\n")
