import Foundation
import ServiceControl

// The privileged helper: a launch daemon that stops macOS system services for the app. launchd starts it when the
// app connects, and it exits when it has been idle, so it is not a process that sits around as root.
#if DEBUG
let allowsDevelopmentSigning = true
#else
let allowsDevelopmentSigning = false
#endif

let service = HelperService()
// Only launchd starts it, as root. Run by hand, it does nothing.
guard getuid() == 0 else {
    service.log.error("Not running as root. Exiting.")
    exit(EXIT_FAILURE)
}
let listener = NSXPCListener(machServiceName: HelperConstants.helperIdentifier)
listener.setConnectionCodeSigningRequirement(HelperConstants.clientRequirement(allowsDevelopmentSigning: allowsDevelopmentSigning))
listener.delegate = service
listener.activate()
// A rejected peer starts the helper but never reaches the delegate, so the clock starts here.
service.exitWhenUnused()
service.log.notice("Helper build \(service.build, privacy: .public) is listening.")
dispatchMain()
