require "json"
require "tempfile"

BLOCK_CONTENT_SETTING = 2
AUTO_PICTURE_IN_PICTURE = "auto_picture_in_picture"
EXIT_STATUS_WHEN_CHROMIUM_IS_OPEN = 75

def block_auto_picture_in_picture(preferences)
  profile = preferences["profile"] ||= {}
  defaults = profile["default_content_setting_values"] ||= {}
  defaults[AUTO_PICTURE_IN_PICTURE] = BLOCK_CONTENT_SETTING
  settings = profile["content_settings"] || {}
  ["exceptions", "partitioned_exceptions"].each do |kind|
    settings[kind]&.delete(AUTO_PICTURE_IN_PICTURE)
  end
end

def require_closed_chromium(directory)
  lock = File.join(directory, "SingletonLock")
  return unless File.exist?(lock) || File.symlink?(lock)

  warn "Quit Chromium completely, then run: ruby #{File.expand_path(__FILE__)}"
  exit EXIT_STATUS_WHEN_CHROMIUM_IS_OPEN
end

def disable_auto_picture_in_picture(directory)
  require_closed_chromium(directory)
  paths = Dir.glob(File.join(directory, "*", "Preferences"))
  changes = paths.filter_map do |path|
    preferences = JSON.parse(File.read(path))
    original = JSON.generate(preferences)
    block_auto_picture_in_picture(preferences)
    updated = JSON.generate(preferences)
    [path, updated] unless updated == original
  end

  changes.each do |path, contents|
    require_closed_chromium(directory)
    Tempfile.create([".orchard-preferences-", ".json"], File.dirname(path)) do |file|
      file.chmod(File.stat(path).mode)
      file.write(contents)
      file.flush
      file.fsync
      File.rename(file.path, path)
    end
  end
  puts "Automatic picture-in-picture blocked in #{paths.length} Chromium profile(s)."
end

if $PROGRAM_NAME == __FILE__
  config = ENV.fetch("XDG_CONFIG_HOME", File.join(Dir.home, ".config"))
  disable_auto_picture_in_picture(File.join(config, "chromium"))
end
