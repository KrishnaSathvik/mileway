import MilewayKit
import SwiftUI

struct PosterScreen: View { let road: Road; var body: some View { Text("poster") } }
struct CompareScreen: View { let ids: [String]; var body: some View { Text("compare") } }
struct SavedScreen: View { var body: some View { Text("saved") } }
struct SettingsScreen: View { var body: some View { Text("settings") } }
@MainActor enum Opener { static func run(_ app: AppModel) {} }
