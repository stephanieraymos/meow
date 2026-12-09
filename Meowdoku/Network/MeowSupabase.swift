import Supabase
import AppShellKit

/// supabase-swift client, used only for the shared What's New screen. Meow has no
/// sign-in, so `accessToken` returns nil: the SDK never starts Auth (no session
/// load, refresh or listener) and requests go out with the anon key. Created
/// lazily, the first time Settings is opened.
enum MeowSupabase {
    private static let client = SupabaseClient(
        supabaseURL: MeowConfig.supabaseURL,
        supabaseKey: MeowConfig.anonKey,
        options: SupabaseClientOptions(auth: .init(accessToken: { nil }))
    )

    @MainActor static func releaseStore() -> ReleaseNotesStore {
        ReleaseNotesStore(client: client, appKey: "meow")
    }
}
