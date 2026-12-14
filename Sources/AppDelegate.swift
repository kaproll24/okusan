import UIKit

@UIApplicationMain
class AppDelegate: UIResponder, UIApplicationDelegate {
    var window: UIWindow?

    func application(_ application: UIApplication,
                     didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?) -> Bool {
        let nav = UINavigationController(rootViewController: InputViewController())
        nav.navigationBar.barStyle = .black
        nav.navigationBar.isTranslucent = false
        nav.navigationBar.barTintColor = .black
        nav.navigationBar.tintColor = UIColor(red: 1, green: 0.27, blue: 0.27, alpha: 1)
        nav.navigationBar.titleTextAttributes = [.foregroundColor: UIColor.white]

        let w = UIWindow(frame: UIScreen.main.bounds)
        w.rootViewController = nav
        w.makeKeyAndVisible()
        window = w
        return true
    }
}
