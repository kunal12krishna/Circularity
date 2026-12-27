import AppKit

final class AppDelegate: NSObject, NSApplicationDelegate {
    private let launch = LaunchArguments(CommandLine.arguments)
    private let singleInstance = SingleInstance()
    private var coordinator: AppCoordinator?
    /// Set when another copy was already running; this copy hands off and quits.
    private var primary: NSRunningApplication?
    private var didFinishLaunching = false
    /// Files from `application(_:open:)` that arrive before launch finishes.
    private var filesOpenedBeforeLaunch: [URL] = []

    func applicationWillFinishLaunching(_ notification: Notification) {
        guard launch.renderPreviewsDirectory == nil, launch.checkThemesFile == nil, !launch.dragTest, !launch.perfReport else { return }
        primary = singleInstance.primaryInstance()
        if primary == nil {
            // Listen before launch finishes: a later copy waits for
            // isFinishedLaunching before it sends, so nothing is missed.
            singleInstance.listen { [weak self] urls in self?.handleHandOff(urls) }
        }
    }

    /// Files (or a bare "show yourself") from a later copy of the app.
    private func handleHandOff(_ urls: [URL]) {
        guard let coordinator else {
            filesOpenedBeforeLaunch += urls
            return
        }
        if urls.isEmpty { coordinator.handleReopen() } else { coordinator.receive(urls, from: .handOff) }
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        didFinishLaunching = true

        if let directory = launch.renderPreviewsDirectory {
            exit(RenderPreviews.run(into: directory) ? 0 : 1)
        }
        if let file = launch.checkThemesFile {
            exit(ThemeCheck.run(file, renderInto: launch.checkThemesRenderDirectory) ? 0 : 1)
        }
        if launch.dragTest {
            DragTest.run()
            return
        }
        if launch.perfReport {
            PerfReport.run(to: launch.perfReportFile)
            return
        }

        let files = filesOpenedBeforeLaunch + launch.files
        filesOpenedBeforeLaunch = []

        if let primary {
            Log.platform.notice("Already running (pid \(primary.processIdentifier, privacy: .public)): handing off \(files.count, privacy: .public) file(s) and quitting")
            singleInstance.handOff(files, to: primary) { NSApp.terminate(nil) }
            return
        }

        #if DEBUG
        // Testing only (scripts/folder-prompt-test.sh): as if no folder had ever been asked about.
        if ProcessInfo.processInfo.environment["CIRCULARITY_FORGET_PREVIEWS"] == "1" { SettingsStore().remove(SettingsKeys.previewPlaces.name) }
        #endif
        let coordinator = AppCoordinator()
        self.coordinator = coordinator
        coordinator.start()
        #if DEBUG
        // Testing only: CIRCULARITY_TOOL=password|editPages|fit|speed|copyText opens that tool on the files.
        if let tool = ProcessInfo.processInfo.environment["CIRCULARITY_TOOL"], !files.isEmpty {
            coordinator.debugChoose(tool, files: files)
            return
        }
        #endif
        coordinator.receive(files, from: .launch)
    }

    func application(_ application: NSApplication, open urls: [URL]) {
        if let primary {
            if didFinishLaunching {
                singleInstance.handOff(urls, to: primary) {}
            } else {
                filesOpenedBeforeLaunch += urls
            }
        } else if let coordinator {
            coordinator.receive(urls, from: .openEvent)
        } else {
            filesOpenedBeforeLaunch += urls
        }
    }

    /// Opening the app again (Finder, Spotlight, `open -a`) while it runs.
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        coordinator?.handleReopen()
        return false
    }

    func applicationSupportsSecureRestorableState(_ app: NSApplication) -> Bool { true }
}
