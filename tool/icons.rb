# Run with the system Ruby and sips on macOS.
require 'json'
require 'tmpdir'

Dir.chdir(File.expand_path('..', __dir__))
source = 'assets/images/app_icon.png'
catalog = 'macos/Runner/Assets.xcassets/AppIcon.appiconset'
Dir.mktmpdir do |tmp|
  png = Hash.new do |cache, size|
    path = File.join(tmp, "#{size}.png")
    abort 'Icon export failed' unless system('sips', '-z', size.to_s, size.to_s, source, '--out', path, out: File::NULL)
    cache[size] = File.binread(path)
  end
  JSON.parse(File.read("#{catalog}/Contents.json")).fetch('images').each do |entry|
    pixels = entry.fetch('size').to_i * entry.fetch('scale').to_i
    File.binwrite("#{catalog}/#{entry.fetch('filename')}", png[pixels])
  end

  # ICO stores a six-byte header, a directory of 16-byte entries, then PNGs.
  sizes = [16, 24, 32, 48, 64, 128, 256]
  header = [0, 1, sizes.length].pack('v3')
  offset = header.bytesize + 16 * sizes.length
  sizes.each do |size|
    side = size % 256 # A zero dimension denotes 256 pixels.
    bytes = png[size].bytesize
    header << [side, side, 0, 0, 1, 32, bytes, offset].pack('C4v2V2')
    offset += bytes
  end
  File.binwrite('windows/runner/resources/app_icon.ico', header + sizes.map { |s| png[s] }.join)
end
