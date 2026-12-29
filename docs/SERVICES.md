# Service descriptions

The text shown under each service, and the problems that lead to it in search. The rules are
in [PRD.md](PRD.md). Categories and permissions are listed there too.

Status: first draft. Descriptions say what a restart is meant to help with. Each one must be
confirmed or corrected when the service is tried on macOS 27.

## Interface

| Name | Process | Description | People might type |
|---|---|---|---|
| Dock | Dock | Fixes a frozen Dock | dock missing, dock stuck, mission control not working, launchpad |
| Finder | Finder | Fixes frozen Finder windows | finder not responding, desktop icons missing, folder won't open |
| Menu Bar Extras | SystemUIServer | Fixes stuck menu bar items | menu bar icon missing, menu bar frozen |
| Control Center | ControlCenter | Fixes a stuck Control Center | control center won't open, wifi icon missing, clock frozen |
| Menu Bar | MenuBarAgent | Fixes a frozen menu bar | menu bar missing, menu bar not responding |
| Window Manager | WindowManager | Fixes Stage Manager and tiling | stage manager stuck, window tiling not working, windows won't snap |
| Wallpaper | WallpaperAgent | Fixes blank or stuck wallpaper | black desktop, wallpaper not changing, high memory wallpaper |

## Notifications & Widgets

| Name | Process | Description | People might type |
|---|---|---|---|
| Notification Center | NotificationCenter | Fixes notifications that won't close | notification stuck, banner won't go away, notification center crashed |
| Notification Delivery | usernoted | Fixes missing app notifications | not getting notifications, no alerts |
| Push Alerts | usernotificationsd | Fixes delayed or missing alerts | notifications late, alerts not showing |
| Focus | donotdisturbd | Fixes a stuck Focus mode | do not disturb won't turn off, focus not syncing |
| Widgets | chronod | Fixes widgets that don't update | widget blank, widget stuck, widget not refreshing |
| Live Activities | liveactivitiesd | Fixes stuck Live Activities | live activity won't go away, live activity missing |

## Audio & Media

| Name | Process | Description | People might type |
|---|---|---|---|
| Audio | coreaudiod | Fixes missing or crackling sound | no sound, speakers not working, microphone not working, audio crackling |
| Audio Routing | audiomxd | Fixes sound on wrong device | wrong speaker, headphones not switching, audio output |
| System Sounds | systemsoundserverd | Fixes missing alert sounds | no alert sound, beep not playing |
| Media Controls | mediaremoted | Fixes unresponsive play and pause | media keys not working, now playing stuck, play button |
| Now Playing | mediaremoteagent | Fixes stuck Now Playing info | wrong song showing, now playing frozen |

## Bluetooth & Devices

| Name | Process | Description | People might type |
|---|---|---|---|
| Bluetooth | bluetoothd | Fixes Bluetooth connection problems | airpods won't connect, bluetooth not working, mouse disconnecting, keyboard disconnected |
| Bluetooth Accounts | bluetoothuserd | Fixes missing paired devices | paired device missing, bluetooth device not showing |
| Bluetooth Low Energy | BTLEServer | Fixes low-energy accessory connections | sensor not connecting, accessory battery missing |
| iPhone & iPad Discovery | AMPDeviceDiscoveryAgent | Fixes iPhone missing in Finder | iphone not showing, ipad not detected, can't sync iphone |
| USB Devices | usbmuxd | Fixes iPhone USB connections | iphone usb not working, cable not recognized, xcode can't see iphone |

## Network

| Name | Process | Description | People might type |
|---|---|---|---|
| Wi-Fi | airportd | Fixes Wi-Fi connection problems | wifi not working, no networks found, wifi keeps dropping |
| Wi-Fi Prompts | WiFiAgent | Fixes missing Wi-Fi prompts | wifi password window, join network not showing |
| DNS & Bonjour | mDNSResponder | Fixes websites that won't load | server not found, dns not working, printer not found, internet connected but no pages |
| DNS Helper | mDNSResponderHelper | Helps DNS recover from errors | dns not working |
| Network Diagnostics | symptomsd | Fixes wrong connection status | says offline, no internet warning |
| VPN & Filters | nesessionmanager | Fixes stuck VPN connections | vpn won't connect, vpn won't disconnect |
| Private Relay | networkserviceproxy | Fixes iCloud Private Relay problems | private relay unavailable, slow browsing |
| Background Transfers | nsurlsessiond | Fixes stuck background downloads | download stuck, high network use |

## AirDrop & Continuity

| Name | Process | Description | People might type |
|---|---|---|---|
| AirDrop & Sharing | sharingd | Fixes AirDrop not finding devices | airdrop not working, can't send file, share menu stuck |
| Nearby Devices | rapportd | Fixes connections between Apple devices | devices can't see each other, sidecar not connecting |
| Handoff | useractivityd | Fixes Handoff and Universal Clipboard | copy paste between iphone and mac, handoff not showing |
| Continuity Camera | ContinuityCaptureAgent | Fixes iPhone used as webcam | iphone camera not showing, continuity camera |
| AirPlay | AirPlayXPCHelper | Fixes AirPlay connection problems | apple tv not showing, can't mirror screen, airplay |
| AirPlay Prompts | AirPlayUIAgent | Fixes missing AirPlay prompts | airplay code not showing |
| AirDrop Wireless Link | wifip2pd | Fixes failing AirDrop transfers | airdrop waiting, airdrop failed, airdrop slow |

## Camera & Display

| Name | Process | Description | People might type |
|---|---|---|---|
| Built-in Camera | appleh13camerad | Fixes the built-in camera | camera not working, facetime camera black, no camera available |
| Camera Capture | cameracaptured | Fixes black camera video | black video, webcam frozen |
| Brightness & Night Shift | corebrightnessd | Fixes brightness and Night Shift | brightness stuck, night shift won't turn off, true tone |
| Screen Recording | replayd | Fixes stuck screen recording | screen recording won't stop, can't record screen, screen sharing in calls |
| Screenshots | screencaptureui | Fixes screenshots that won't work | screenshot not working, screenshot toolbar stuck |

## Spotlight

| Name | Process | Description | People might type |
|---|---|---|---|
| Spotlight | Spotlight | Fixes a stuck Spotlight window | spotlight won't open, search bar frozen, command space |
| Spotlight Index | mds | Fixes missing file results | can't find files, high cpu mds, indexing stuck |
| App Search Index | corespotlightd | Fixes missing app results | mail search not working, notes search empty, high cpu corespotlightd |

## iCloud & Accounts

| Name | Process | Description | People might type |
|---|---|---|---|
| iCloud Drive | bird | Fixes stuck iCloud Drive syncing | icloud not syncing, file waiting to upload, icloud drive stuck |
| iCloud Sync | cloudd | Fixes apps not syncing | notes not syncing, icloud data old |
| Cloud Storage | fileproviderd | Fixes stuck cloud files | dropbox stuck, google drive not syncing, onedrive, file won't download |
| Accounts | accountsd | Fixes repeated account prompts | keeps asking for password, account error |
| Apple Account Sign-In | akd | Fixes Apple Account sign-in | can't sign in, verification code not showing, apple id |
| Push Connection | apsd | Fixes delayed messages and alerts | push not working, messages arrive late |

## Photos

| Name | Process | Description | People might type |
|---|---|---|---|
| Photos Library | photolibraryd | Fixes Photos not loading | photos won't open, photos library stuck |
| iCloud Photos | cloudphotod | Fixes stuck iCloud Photos syncing | photos not syncing, photos not uploading |
| Photo Analysis | photoanalysisd | Calms busy photo analysis | high cpu photoanalysisd, fan loud, mac hot |
| Media Analysis | mediaanalysisd | Calms busy media analysis | high cpu mediaanalysisd, fan loud, mac hot |

## Messages & Calls

| Name | Process | Description | People might type |
|---|---|---|---|
| Messages | imagent | Fixes messages that won't send | imessage not working, messages not syncing |
| iMessage & FaceTime ID | identityservicesd | Fixes iMessage and FaceTime activation | waiting for activation, imessage signed out |
| Calls | callservicesd | Fixes FaceTime and phone calls | facetime not ringing, call won't end, can't answer iphone calls |

## Keyboard, Clipboard & Fonts

| Name | Process | Description | People might type |
|---|---|---|---|
| Clipboard | pboard | Fixes copy and paste | can't copy, can't paste, clipboard stuck |
| Input Menu | TextInputMenuAgent | Fixes the input source menu | keyboard language missing, input menu gone |
| Input Switcher | TextInputSwitcher | Fixes switching keyboard languages | can't change keyboard language, globe key |
| Spelling | AppleSpell | Fixes spelling and autocorrect | autocorrect not working, spell check stuck |
| Fonts | fontd | Fixes missing or garbled fonts | fonts not showing, strange characters, wrong font |
| Keyboard & Mouse Input | hidd | Fixes unresponsive keyboard or mouse | keyboard not typing, trackpad not working, mouse lag |

## Siri & Intelligence

| Name | Process | Description | People might type |
|---|---|---|---|
| Siri | Siri | Fixes a stuck Siri window | siri won't close, siri frozen |
| Siri Requests | assistantd | Fixes Siri not answering | siri not responding, siri not working |
| Voice Listening | corespeechd | Fixes "Hey Siri" detection | hey siri not working, siri can't hear me |
| Personal Intelligence | intelligenceplatformd | Fixes outdated personal suggestions | suggestions wrong, high cpu intelligenceplatformd |
| Apple Intelligence Models | modelmanagerd | Fixes stuck Apple Intelligence | writing tools not working, apple intelligence stuck |

## Caches & Previews

| Name | Process | Description | People might type |
|---|---|---|---|
| Icons | iconservicesagent | Fixes wrong or blank icons | app icon missing, generic icon, icons blank |
| Icon Cache | iconservicesd | Fixes icons that don't update | old icon showing, icon not updating |
| Quick Look | quicklookd | Fixes blank file previews | space bar preview not working, preview blank |
| Preferences | cfprefsd | Fixes settings that don't stick | settings not saving, defaults not applied |
| Open With | lsd | Fixes wrong default apps | file opens in wrong app, duplicate open with, link won't open |

## Location, Calendar & Home

| Name | Process | Description | People might type |
|---|---|---|---|
| Location | locationd | Fixes wrong or missing location | location not working, wrong time zone, maps can't find me |
| Significant Locations | routined | Fixes wrong location-based suggestions | commute suggestions wrong |
| Calendar | calaccessd | Fixes missing calendar events | calendar not updating, events missing |
| Reminders | remindd | Fixes reminders not syncing | reminders missing, reminder not showing |
| Home | homed | Fixes unresponsive Home accessories | home app no response, lights not responding |

## Backup & Updates

| Name | Process | Description | People might type |
|---|---|---|---|
| Time Machine | backupd | Fixes a stuck backup | time machine stuck, preparing backup, backup won't finish |
| Software Update | softwareupdated | Fixes stuck update checks | update not showing, checking for updates forever, update won't download |
| App Store | appstoreagent | Fixes stuck app downloads | app won't install, app update stuck, app store waiting |
