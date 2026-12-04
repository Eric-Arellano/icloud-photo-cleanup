public enum AppVersion {
    public static func label(infoDictionary: [String: Any]) -> String {
        guard let version = infoDictionary["CFBundleShortVersionString"] as? String else {
            return "Unknown version"
        }
        guard let build = infoDictionary["CFBundleVersion"] as? String else {
            return "Version \(version)"
        }
        return "Version \(version) (\(build))"
    }
}
