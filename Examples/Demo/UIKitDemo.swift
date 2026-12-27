import AgeAssuranceKit
import Observation
import UIKit

@main
final class AppDelegate: UIResponder, UIApplicationDelegate {
    let session = DemoSession()

    func application(_ application: UIApplication, configurationForConnecting session: UISceneSession,
                     options: UIScene.ConnectionOptions) -> UISceneConfiguration {
        let configuration = UISceneConfiguration(name: nil, sessionRole: session.role)
        configuration.delegateClass = SceneDelegate.self
        return configuration
    }
}

final class SceneDelegate: UIResponder, UIWindowSceneDelegate {
    var window: UIWindow?

    func scene(_ scene: UIScene, willConnectTo session: UISceneSession, options: UIScene.ConnectionOptions) {
        guard let scene = scene as? UIWindowScene, let app = UIApplication.shared.delegate as? AppDelegate else { return }
        let window = UIWindow(windowScene: scene)
        window.rootViewController = UINavigationController(rootViewController: AccessController(session: app.session))
        self.window = window
        window.makeKeyAndVisible()
    }

    func sceneDidBecomeActive(_ scene: UIScene) {
        let navigation = window?.rootViewController as? UINavigationController
        (navigation?.visibleViewController as? AccessController)?.check()
    }
}

final class AccessController: UITableViewController {
    private let session: DemoSession

    init(session: DemoSession) {
        self.session = session
        super.init(style: .insetGrouped)
    }

    required init?(coder: NSCoder) { nil }

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "Age assurance"
        navigationController?.navigationBar.prefersLargeTitles = true
        view.tintColor = .systemTeal
        tableView.allowsSelection = false
        observe()
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        check()
    }

    func check() {
        guard viewIfLoaded?.window?.isKeyWindow == true else { return }
        Task { await session.manager.check(in: .viewController(self)) }
    }

    // Observation tracking fires once before mutation. Re-register on the next actor turn.
    private func observe() {
        withObservationTracking {
            _ = session.manager.status
            _ = session.scenario
            tableView.reloadData()
        } onChange: { [weak self] in
            Task { @MainActor in self?.observe() }
        }
    }

    override func numberOfSections(in tableView: UITableView) -> Int { 2 }

    override func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        section == 0 ? (session.isMock ? 2 : 1) : Feature.examples.count
    }

    override func tableView(_ tableView: UITableView, titleForHeaderInSection section: Int) -> String? {
        section == 0 ? (session.isMock ? "Simulated account" : "Apple account") : "Feature access"
    }

    override func tableView(_ tableView: UITableView, titleForFooterInSection section: Int) -> String? {
        section == 1 ? "Profiles require 13+. Messaging requires 16+ without communication limits. Data sharing requires a confirmed adult." : nil
    }

    override func tableView(_ tableView: UITableView, cellForRowAt path: IndexPath) -> UITableViewCell {
        let cell = UITableViewCell(style: .value1, reuseIdentifier: nil)
        var content = cell.defaultContentConfiguration()
        if path.section == 1 {
            let feature = Feature.examples[path.row]
            content.text = feature.id
            content.image = UIImage(systemName: feature.symbol)
            let allowed = feature.allowed(by: session.manager)
            content.secondaryText = allowed ? "Allowed" : "Blocked"
            content.secondaryTextProperties.color = allowed ? .systemTeal : .secondaryLabel
            cell.accessibilityIdentifier = feature.id
            cell.accessibilityLabel = feature.id
            cell.accessibilityValue = content.secondaryText
        } else if path.row == 0 && session.isMock {
            content.text = "Scenario"
            let button = UIButton(configuration: .plain())
            button.setTitle(session.scenario.rawValue, for: .normal)
            button.accessibilityLabel = "Scenario"
            button.menu = UIMenu(children: Scenario.allCases.map { scenario in
                UIAction(title: scenario.rawValue, state: scenario == session.scenario ? .on : .off) { [weak self] _ in
                    self?.session.select(scenario)
                    self?.check()
                }
            })
            button.showsMenuAsPrimaryAction = true
            button.sizeToFit()
            cell.accessoryView = button
        } else {
            content.text = session.manager.status.summary
            content.image = UIImage(systemName: "shield.lefthalf.filled")
            if case .temporarilyUnavailable = session.manager.status {
                let button = UIButton(configuration: .plain(), primaryAction: UIAction(title: "Retry") { [weak self] _ in
                    self?.session.manager.invalidate()
                    self?.check()
                })
                button.sizeToFit()
                cell.accessoryView = button
            }
        }
        cell.contentConfiguration = content
        return cell
    }
}
