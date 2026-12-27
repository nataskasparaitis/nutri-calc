# frozen_string_literal: true

require "open3"

# Decode only the first frame of an explicitly recognized raster format.
# Neither filenames nor URLs from a retailer are passed to the subprocess.
class Catalog::PhotoDecoder
  LIMITS = %w[-limit list-length 4 -limit width 6000 -limit height 6000
    -limit memory 128MiB -limit map 0 -limit disk 0 -limit thread 1 -limit time 8].freeze
  RESIZE = %w[-auto-orient -background white -alpha remove -alpha off -colorspace sRGB
    -resize 160x160 -bordercolor white -border 1 -fuzz 12% -trim +repage
    -format %w,%h: -write info:- -resize 16x16! -depth 8 rgb:-].freeze

  def self.command
    ENV.fetch("CATALOG_IMAGE_TOOL") do
      Gem.win_platform? ? Rails.root.join(".bundle/imagemagick/magick.exe").to_s : "convert"
    end
  end

  def self.raster(bytes, options)
    format = case bytes
    when /\A\x89PNG\r\n\x1a\n/n then "png"
    when /\A\xff\xd8\xff/n then "jpeg"
    when /\ARIFF....WEBP/mn then "webp"
    end
    return unless format

    result, _, status = Open3.capture3(command, *LIMITS, "#{format}:-[0]", *options, stdin_data: bytes, binmode: true)
    result if status.success?
  end

  def self.call(bytes)
    result = raster(bytes, RESIZE)
    return unless result

    size, _, pixels = result.partition(":")
    return unless size.match?(/\A\d{1,3},\d{1,3}\z/) && pixels.bytesize == 768

    width, height = size.split(",").map(&:to_i)
    return if width < 8 || height < 8 || pixels.scan(/.../mn).uniq.size < 8

    [ width, height ].pack("CC") + pixels
  end
end
