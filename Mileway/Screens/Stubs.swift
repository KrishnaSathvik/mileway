import MilewayKit
import SwiftUI

struct PageView: View { let page: Page; var body: some View { Text("page") } }
struct FollowScreen: View { let request: FollowRequest; var body: some View { Text("follow") } }
struct PosterScreen: View { let road: Road; var body: some View { Text("poster") } }
struct SearchScreen: View { var body: some View { Text("search") } }
struct DiscoverScreen: View { var body: some View { Text("discover") } }
struct CompareScreen: View { let ids: [String]; var body: some View { Text("compare") } }
struct SavedScreen: View { var body: some View { Text("saved") } }
struct LayersSheet: View { var body: some View { Text("layers") } }
struct HereSheet: View { let show: (Road, Coordinate) -> Void; var body: some View { Text("here") } }
struct SettingsScreen: View { var body: some View { Text("settings") } }
@MainActor enum Opener { static func run(_ app: AppModel) {} }
