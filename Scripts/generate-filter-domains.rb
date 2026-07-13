#!/usr/bin/env ruby
# frozen_string_literal: true

require "fileutils"

root = File.expand_path(ARGV.fetch(0))
output = File.expand_path(ARGV.fetch(1, "Core/Sources/HeliumCore/BundledFilterDomains.swift"))
limit = Integer(ENV.fetch("HELIUM_FILTER_DOMAIN_LIMIT", "4000"), 10)

sources = {
  ads: File.join(root, "thirdparties/easylist/easylist.txt"),
  trackers: File.join(root, "thirdparties/easylist/easyprivacy.txt")
}

def unconditional_domains(path)
  File.foreach(path, chomp: true).each_with_object([]) do |line, domains|
    match = line.match(/\A\|\|([A-Za-z0-9.-]+)\^\z/)
    next unless match

    domain = match[1].downcase
    labels = domain.split(".")
    next if labels.length < 2
    next unless labels.all? { |label| label.match?(/\A[A-Za-z0-9](?:[A-Za-z0-9-]*[A-Za-z0-9])?\z/) }

    domains << domain
  end.uniq
end

def evenly_spaced(items, limit)
  raise "not enough unconditional filters (#{items.length} < #{limit})" if items.length < limit
  return items if items.length == limit

  Array.new(limit) do |index|
    source_index = (index * (items.length - 1).fdiv(limit - 1)).round
    items.fetch(source_index)
  end
end

ads = evenly_spaced(unconditional_domains(sources.fetch(:ads)), limit)
trackers = evenly_spaced(unconditional_domains(sources.fetch(:trackers)), limit)
revision = IO.popen(["git", "-C", root, "rev-parse", "HEAD"], &:read).strip
raise "could not read uAssets revision" unless $?.success? && !revision.empty?

swift = <<~SWIFT
  // Generated from the GPL-3.0 uBlock Origin uAssets repository, including its
  // mirrored EasyList and EasyPrivacy inputs by the EasyList authors.
  // Source revision: #{revision}
  // Only unconditional, whole-host network filters are included. Site-scoped
  // rules and uBO procedural/scriptlet rules are intentionally not flattened.

  enum BundledFilterDomains {
      static let ads = adsText.split(separator: "\\n").map(String.init)
      static let trackers = trackerText.split(separator: "\\n").map(String.init)

      private static let adsText = """
  #{ads.join("\n")}
  """

      private static let trackerText = """
  #{trackers.join("\n")}
  """
  }
SWIFT

FileUtils.mkdir_p(File.dirname(output))
File.write(output, swift)
puts "wrote #{ads.length} ad domains and #{trackers.length} tracker domains to #{output}"
