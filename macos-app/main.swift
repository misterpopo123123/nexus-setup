import AppKit
import CryptoKit
import WebKit

private struct WebUpdateManifest: Decodable {
    let revision: String
    let files: [String: String]
}

final class NexusAppDelegate: NSObject, NSApplicationDelegate, WKUIDelegate {
    private let port = 8765
    private let webFiles = [
        "index.html",
        "NEXUS-standalone.html",
        "manifest.webmanifest",
        "service-worker.js",
        "nexus-icon.svg",
        "nexus-icon-192.png",
        "nexus-icon-512.png",
        "apple-touch-icon.png",
        "server.py",
    ]
    private let updateBaseURL = URL(string: "https://misterpopo123123.github.io/nexus-setup/")!
    private var serverProcess: Process?
    private var window: NSWindow?
    private var webView: WKWebView?
    private var webRootURL: URL?
    private var updateRevisionURL: URL?
    private var updateCheckInProgress = false
    private var serverRestartRequested = false
    private var reloadAfterServerRestart = false
    private var isShuttingDown = false
    private var serverStartGeneration = 0
    private var updateTimer: Timer?
    private var readinessChecks = 0

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.regular)
        do {
            let paths = try prepareWebRoot()
            webRootURL = paths.webRoot
            updateRevisionURL = paths.revisionFile
        } catch {
            NSLog("NEXUS: no se pudo preparar la carpeta de actualizaciones: %@", error.localizedDescription)
        }
        startServer()
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        true
    }

    func applicationWillTerminate(_ notification: Notification) {
        isShuttingDown = true
        if let process = serverProcess, process.isRunning {
            process.terminate()
        }
    }

    func webView(
        _ webView: WKWebView,
        createWebViewWith configuration: WKWebViewConfiguration,
        for navigationAction: WKNavigationAction,
        windowFeatures: WKWindowFeatures
    ) -> WKWebView? {
        if navigationAction.targetFrame == nil, let url = navigationAction.request.url {
            NSWorkspace.shared.open(url)
        }
        return nil
    }

    func webView(
        _ webView: WKWebView,
        runJavaScriptConfirmPanelWithMessage message: String,
        initiatedByFrame frame: WKFrameInfo,
        completionHandler: @escaping (Bool) -> Void
    ) {
        let alert = NSAlert()
        alert.messageText = message
        alert.alertStyle = .warning
        alert.addButton(withTitle: "Cancelar")
        alert.addButton(withTitle: "Continuar")

        guard let window = webView.window else {
            completionHandler(alert.runModal() == .alertSecondButtonReturn)
            return
        }

        alert.beginSheetModal(for: window) { response in
            completionHandler(response == .alertSecondButtonReturn)
        }
    }

    func webView(
        _ webView: WKWebView,
        runOpenPanelWith parameters: WKOpenPanelParameters,
        initiatedByFrame frame: WKFrameInfo,
        completionHandler: @escaping ([URL]?) -> Void
    ) {
        let panel = NSOpenPanel()
        panel.canChooseFiles = !parameters.allowsDirectories
        panel.canChooseDirectories = parameters.allowsDirectories
        panel.allowsMultipleSelection = parameters.allowsMultipleSelection
        panel.canCreateDirectories = false
        panel.prompt = "Seleccionar"

        let finishSelection: (NSApplication.ModalResponse) -> Void = { response in
            completionHandler(response == .OK ? panel.urls : nil)
        }

        if let window = webView.window {
            panel.beginSheetModal(for: window, completionHandler: finishSelection)
        } else {
            panel.begin(completionHandler: finishSelection)
        }
    }

    private func startServer() {
        serverStartGeneration += 1
        let generation = serverStartGeneration
        let bundledServerPath = Bundle.main.resourceURL?.appendingPathComponent("server.py").path
        guard let serverPath = webRootURL?.appendingPathComponent("server.py").path ?? bundledServerPath,
              FileManager.default.fileExists(atPath: serverPath) else {
            showError("No se encontró el servidor local dentro de NEXUS.")
            return
        }

        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/env")
        process.arguments = ["python3", serverPath]
        var environment = ProcessInfo.processInfo.environment
        if let webRootURL {
            environment["NEXUS_WEB_ROOT"] = webRootURL.path
        } else {
            environment.removeValue(forKey: "NEXUS_WEB_ROOT")
        }
        process.environment = environment
        process.standardOutput = FileHandle.nullDevice
        process.standardError = FileHandle.nullDevice
        process.terminationHandler = { [weak self] process in
            DispatchQueue.main.async {
                guard let self else { return }
                guard !self.isShuttingDown else { return }
                if self.serverRestartRequested {
                    self.serverRestartRequested = false
                    self.serverProcess = nil
                    self.readinessChecks = 0
                    self.startServer()
                    return
                }
                guard process.terminationStatus != 0 else { return }
                self.showError("El servidor de NEXUS se cerró inesperadamente.")
            }
        }

        do {
            try process.run()
            serverProcess = process
            waitForServer(generation: generation)
        } catch {
            showError("No se pudo iniciar el servidor local de NEXUS. Comprueba que Python 3 esté instalado.\n\n\(error.localizedDescription)")
        }
    }

    private func waitForServer(generation: Int) {
        readinessChecks += 1
        guard let url = URL(string: "http://localhost:\(port)/api/health") else {
            showError("La dirección local de NEXUS no es válida.")
            return
        }

        var request = URLRequest(url: url)
        request.setValue("http://localhost:\(port)", forHTTPHeaderField: "Origin")

        URLSession.shared.dataTask(with: request) { [weak self] data, response, error in
            DispatchQueue.main.async {
                guard let self else { return }
                guard self.serverStartGeneration == generation else { return }
                if error == nil,
                   let response = response as? HTTPURLResponse,
                   response.statusCode == 200,
                   data != nil {
                    if self.reloadAfterServerRestart {
                        self.reloadAfterServerRestart = false
                        self.webView?.reload()
                    } else {
                        self.showApplication()
                    }
                    return
                }

                if self.readinessChecks >= 60 {
                    self.showError("NEXUS no pudo iniciar el servidor local en el puerto \(self.port).")
                    return
                }

                DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) {
                    self.waitForServer(generation: generation)
                }
            }
        }.resume()
    }

    private func showApplication() {
        let contentController = WKUserContentController()
        contentController.addUserScript(WKUserScript(
            source: "window.nexusNativeApp = true;",
            injectionTime: .atDocumentStart,
            forMainFrameOnly: true
        ))
        let configuration = WKWebViewConfiguration()
        configuration.userContentController = contentController

        let browser = WKWebView(frame: .zero, configuration: configuration)
        browser.uiDelegate = self
        browser.setValue(false, forKey: "drawsBackground")
        browser.load(URLRequest(url: URL(string: "http://localhost:\(port)/index.html")!))

        let appWindow = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 1200, height: 820),
            styleMask: [.titled, .closable, .miniaturizable, .resizable],
            backing: .buffered,
            defer: false
        )
        appWindow.title = "NEXUS"
        appWindow.minSize = NSSize(width: 640, height: 480)
        appWindow.center()
        appWindow.contentView = browser
        appWindow.makeKeyAndOrderFront(nil)

        webView = browser
        window = appWindow
        NSApp.activate(ignoringOtherApps: true)
        checkForUpdates()
        updateTimer = Timer.scheduledTimer(withTimeInterval: 15 * 60, repeats: true) { [weak self] _ in
            self?.checkForUpdates()
        }
    }

    private func prepareWebRoot() throws -> (webRoot: URL, revisionFile: URL) {
        guard let applicationSupport = FileManager.default.urls(
            for: .applicationSupportDirectory,
            in: .userDomainMask
        ).first else {
            throw NSError(domain: "NEXUS", code: 1, userInfo: [
                NSLocalizedDescriptionKey: "No se encontró la carpeta de soporte de la aplicación.",
            ])
        }

        let appSupport = applicationSupport.appendingPathComponent("NEXUS", isDirectory: true)
        let webRoot = appSupport.appendingPathComponent("Web", isDirectory: true)
        let revisionFile = appSupport.appendingPathComponent("web-revision")
        try FileManager.default.createDirectory(at: webRoot, withIntermediateDirectories: true)

        guard let resources = Bundle.main.resourceURL else {
            throw NSError(domain: "NEXUS", code: 2, userInfo: [
                NSLocalizedDescriptionKey: "No se encontraron los recursos incluidos con NEXUS.",
            ])
        }

        for filename in webFiles {
            let destination = webRoot.appendingPathComponent(filename)
            guard !FileManager.default.fileExists(atPath: destination.path) else { continue }
            let source = resources.appendingPathComponent(filename)
            guard FileManager.default.fileExists(atPath: source.path) else {
                throw NSError(domain: "NEXUS", code: 3, userInfo: [
                    NSLocalizedDescriptionKey: "Falta el recurso \(filename) dentro de NEXUS.",
                ])
            }
            try FileManager.default.copyItem(at: source, to: destination)
        }

        return (webRoot, revisionFile)
    }

    private func checkForUpdates() {
        guard !updateCheckInProgress, let revisionURL = updateRevisionURL else { return }
        updateCheckInProgress = true

        var request = URLRequest(url: updateBaseURL.appendingPathComponent("version.json"))
        request.cachePolicy = .reloadIgnoringLocalAndRemoteCacheData
        request.timeoutInterval = 15

        URLSession.shared.dataTask(with: request) { [weak self] data, response, error in
            guard let self else { return }
            guard error == nil,
                  let data,
                  let response = response as? HTTPURLResponse,
                  response.statusCode == 200 else {
                self.finishUpdateCheck(error: error ?? self.updateError("El servidor de actualizaciones no respondió correctamente."))
                return
            }

            do {
                let manifest = try JSONDecoder().decode(WebUpdateManifest.self, from: data)
                guard manifest.revision.range(of: "^[0-9a-f]{40}$", options: .regularExpression) != nil,
                      Set(manifest.files.keys) == Set(self.webFiles),
                      manifest.files.values.allSatisfy({
                          $0.range(of: "^[0-9a-f]{64}$", options: .regularExpression) != nil
                      }) else {
                    throw self.updateError("El manifiesto de actualizaciones no es válido.")
                }

                let installedRevision = try? String(contentsOf: revisionURL, encoding: .utf8)
                if installedRevision?.trimmingCharacters(in: .whitespacesAndNewlines) == manifest.revision {
                    self.finishUpdateCheck()
                    return
                }

                self.downloadWebFiles(manifest: manifest) { result in
                    switch result {
                    case .success(let downloadedFiles):
                        do {
                            guard let webRoot = self.webRootURL else {
                                throw self.updateError("No está disponible la carpeta local de la aplicación.")
                            }
                            let serverURL = webRoot.appendingPathComponent("server.py")
                            let serverNeedsRestart = (try? Data(contentsOf: serverURL)) != downloadedFiles["server.py"]
                            for filename in self.webFiles {
                                guard let contents = downloadedFiles[filename] else {
                                    throw self.updateError("Falta \(filename) en la descarga.")
                                }
                                try contents.write(
                                    to: webRoot.appendingPathComponent(filename),
                                    options: .atomic
                                )
                            }
                            try Data(manifest.revision.utf8).write(to: revisionURL, options: .atomic)
                            DispatchQueue.main.async {
                                self.finishUpdateCheck()
                                if serverNeedsRestart {
                                    self.reloadAfterServerRestart = true
                                    self.restartServerForUpdate()
                                } else {
                                    self.webView?.reload()
                                }
                            }
                        } catch {
                            self.finishUpdateCheck(error: error)
                        }
                    case .failure(let error):
                        self.finishUpdateCheck(error: error)
                    }
                }
            } catch {
                self.finishUpdateCheck(error: error)
            }
        }.resume()
    }

    private func restartServerForUpdate() {
        guard let process = serverProcess, process.isRunning else {
            readinessChecks = 0
            startServer()
            return
        }
        serverRestartRequested = true
        process.terminate()
    }

    private func downloadWebFiles(
        manifest: WebUpdateManifest,
        index: Int = 0,
        downloadedFiles: [String: Data] = [:],
        completion: @escaping (Result<[String: Data], Error>) -> Void
    ) {
        guard index < webFiles.count else {
            completion(.success(downloadedFiles))
            return
        }

        let filename = webFiles[index]
        var request = URLRequest(url: updateBaseURL.appendingPathComponent(filename))
        request.cachePolicy = .reloadIgnoringLocalAndRemoteCacheData
        request.timeoutInterval = 20

        URLSession.shared.dataTask(with: request) { [weak self] data, response, error in
            guard let self else { return }
            guard error == nil,
                  let data,
                  data.count <= 5 * 1024 * 1024,
                  let response = response as? HTTPURLResponse,
                  response.statusCode == 200 else {
                completion(.failure(error ?? self.updateError("No se pudo descargar \(filename).")))
                return
            }

            let digest = SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
            guard digest == manifest.files[filename] else {
                completion(.failure(self.updateError("La descarga de \(filename) no coincide con su verificación.")))
                return
            }

            var files = downloadedFiles
            files[filename] = data
            self.downloadWebFiles(
                manifest: manifest,
                index: index + 1,
                downloadedFiles: files,
                completion: completion
            )
        }.resume()
    }

    private func finishUpdateCheck(error: Error? = nil) {
        DispatchQueue.main.async {
            self.updateCheckInProgress = false
            if let error {
                NSLog("NEXUS: no se pudo completar la actualización web: %@", error.localizedDescription)
            }
        }
    }

    private func updateError(_ message: String) -> NSError {
        NSError(domain: "NEXUS", code: 4, userInfo: [NSLocalizedDescriptionKey: message])
    }

    private func showError(_ message: String) {
        let alert = NSAlert()
        alert.messageText = "No se pudo abrir NEXUS"
        alert.informativeText = message
        alert.alertStyle = .critical
        alert.addButton(withTitle: "Cerrar")
        alert.runModal()
        NSApp.terminate(nil)
    }
}

let application = NSApplication.shared
let appDelegate = NexusAppDelegate()
application.delegate = appDelegate
application.setActivationPolicy(.regular)
application.run()
