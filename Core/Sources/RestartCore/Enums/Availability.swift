/// Whether a service can be restarted right now.
public enum Availability: Equatable, Sendable { case ready, needsHelper, notRunning, missing }
