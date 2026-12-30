cask "killall" do
  version "VERSION"
  sha256 "SHA256"

  url "https://github.com/ataberkturan/killall-macos/releases/download/v#{version}/KillAll-#{version}.zip"
  name "KillAll"
  desc "Menu bar app that restarts stuck system services"
  homepage "https://github.com/ataberkturan/killall-macos"

  livecheck do
    url :url
    strategy :github_latest
  end

  auto_updates true
  depends_on macos: :sequoia

  app "KillAll.app"

  uninstall quit: "com.ataberkturan.killall-macos"

  zap trash: [
    "~/Library/Caches/com.ataberkturan.killall-macos",
    "~/Library/HTTPStorages/com.ataberkturan.killall-macos",
    "~/Library/Preferences/com.ataberkturan.killall-macos.plist",
  ]
end
