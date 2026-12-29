/// Processes nobody may restart: not the app, not the helper. Both compile this list in.
public enum LockedServices {
    // MARK: - Properties
    public enum Reason: Equatable, Sendable { case endsSession, unsafe }

    /// Restarting either one closes the login session and every open app.
    static let endsSession: Set<String> = ["WindowServer", "loginwindow"]

    /// The first line is the PRD's list. The rest is locked until someone has tried it on purpose: each one is
    /// trusted by the whole system, or stops apps and the session when it goes away.
    static let unsafe: Set<String> = [
        "launchd", "watchdogd", "logd", "opendirectoryd", "securityd",
        "runningboardd", "launchservicesd", "coreservicesd", "notifyd", "distnoted", "configd", "powerd",
        "kernelmanagerd", "diskarbitrationd", "fseventsd", "apfsd", "revisiond", "UserEventAgent", "logind",
        "sessionlogoutd", "SecurityAgent", "coreauthd", "biometrickitd", "securityd_system", "secd", "secinitd",
        "keybagd", "usermanagerd", "trustd", "trustdFileHelper", "syspolicyd", "amfid", "sandboxd", "tccd",
        "endpointsecurityd", "sysextd", "cryptexd", "smd", "backgroundtaskmanagementd", "containermanagerd", "containermanagerd_system", "taskgated", "xpcroleaccountd", "logd_helper",
        "syslogd", "diagnosticd", "thermalmonitord", "installd", "system_installd", "mobileassetd",
        // Disks, firmware and keys. Stopping one can detach a mounted disk image or cut off an accessory's firmware update.
        "diskimagesiod", "hdiejectd", "fskitd", "storagekitd", "autofsd", "automountd", "filecoordinationd",
        "accessoryupdaterd", "uarpd", "uarpassetmanagerd", "suhelperd", "mobileactivationd", "applekeystored", "seputil",
        "AppleCredentialManagerDaemon", "coreautha", "ctkd", "ctkahp", "remoted", "usbpowerd", "ioupsd", "IOMFB_bics_daemon",
        "userfsd", "userfs_helper", "fskit_helper", "corestoragehelperd", "MobileStorageMounter", "retimerd",
        "wifiFirmwareLoader", "efilogin-helper", "xartstorageremoted",
        // Installing, moving to a new Mac and erasing. Half done is worse than stuck.
        "installcoordinationd", "appinstalld", "systemmigrationd", "mobile_obliterator", "taskgated-helper",
        // Protection and management. Stopping one, even for a moment, is not this app's business.
        "xprotectd", "XProtect", "XProtectPluginService", "MRT", "socketfilterfw", "Firewall", "auditd",
        "authorizationhost", "userauthd", "systemkeychain", "filevaultd", "FDERecoveryAgent", "corestoraged",
        "mdmclient", "ManagedClient", "ManagedClientAgent", "appleeventsd", "KernelEventAgent",
        "kernelmanager_helper", "bootinstalld", "erasecontentsettingshelperd", "DumpPanic",
    ]

    // MARK: - Methods
    public static func reason(forProcessNamed name: String) -> Reason? {
        endsSession.contains(name) ? .endsSession : unsafe.contains(name) ? .unsafe : nil
    }
}
