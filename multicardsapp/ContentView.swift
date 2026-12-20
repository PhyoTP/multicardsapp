import SwiftUI
struct ContentView: View {
    @Environment(UserManager.self) var userManager: UserManager
    @Environment(SetsManager.self) var setsManager: SetsManager
    @Environment(LocalSetsManager.self) var localSetsManager: LocalSetsManager
    @State private var selection = "home"
    init() {
        let appearance = UINavigationBarAppearance()
        appearance.largeTitleTextAttributes = [
            .font : UIFont(name: "AvenirNext-bold", size: 34) ?? UIFont.boldSystemFont(ofSize: 34)
        ]
        appearance.titleTextAttributes = [
            .font : UIFont(name: "AvenirNext-bold", size: 18) ?? UIFont.boldSystemFont(ofSize: 18)
        ]
        
        UINavigationBar.appearance().standardAppearance = appearance
        UINavigationBar.appearance().scrollEdgeAppearance = appearance
    }
    @AppStorage("isDone") var done = false
    @State private var searchText: String = ""
    private var filteredSets: [SetCover] {
        let sets = localSetsManager.setCovers + (setsManager.sets ?? [])
        let query = searchText.lowercased()
        return sets.filter { $0.name.lowercased().contains(query) }
    }

    var body: some View {
        VStack(spacing: 0){
            if done {
                TabView(selection: $selection) {
                    Tab(value: "library"){
                        LibraryView()
                    }label: {
                        Label("Library", systemImage: "books.vertical")
                    }
                    Tab(value: "home"){
                        NewHomeView()
                    }label: {
                        Label("Home", systemImage: "house")
                    }
                    Tab(value: "settings") {
                        SettingsView()
                    }label: {
                        Label("Settings", systemImage: "gear")
                    }
                    Tab(value: "search", role: .search) {
                        
                        NavigationStack{
                            if searchText.isEmpty{
                                VStack{
                                    Image(systemName: "rectangle.and.pencil.and.ellipsis")
                                        .font(.system(size: 60))
                                    Text("Search for study sets...")
                                }
                                .foregroundStyle(.gray)
                                .padding()
                                .multilineTextAlignment(.center)
                                .frame(maxWidth: .infinity, maxHeight: .infinity)
                                .background(bg)
                            } else if filteredSets.isEmpty {
                                VStack{
                                    Image(systemName: "questionmark.text.page")
                                        .font(.system(size: 60))
                                    Text("No results found, are you sure you're searching for the right thing?")
                                }
                                .foregroundStyle(.gray)
                                .padding()
                                .multilineTextAlignment(.center)
                                .frame(maxWidth: .infinity, maxHeight: .infinity)
                                .background(bg)
                            }else{
                                List{
                                    Section{
                                        ForEach(filteredSets) { filteredSet in
                                            RedirectSetView(set: filteredSet)
                                        }
                                    }
                                    .listRowBackground(back)
                                }
                                .unifiedBackground()
                            }
                        }
                        
                        .searchable(text: $searchText)
                    }
                }
                .onAppear(){
                    userManager.relogin()
                    selection = "home"
                }
                .tabViewSearchActivation(.searchTabSelection)
            } else {
                Spacer()
                StartView()
                Spacer()
            }
        }
        .ignoresSafeArea()
        .safeAreaInset(edge: .top){
            CheckOfflineView()
        }
        
    }
}
struct CheckOfflineView: View {
    @Environment(SetsManager.self) private var setsManager
    @State private var isDismissed = false

    private let uptimeURL = URL(string: "https://stats.uptimerobot.com/rX1n6yYoIp/799271942")

    var body: some View {
        if !isDismissed {
            switch setsManager.connectionState {
            case .connected:
                EmptyView()
            case .checking:
                banner(Text("Checking connection..."), checking: true)
            case .suspended:
                banner(Text("Multicards API is currently suspended until further notice."))
            case .failed(let message):
                banner(Text(message), failed: true)
            }
        }
    }

    private func banner(_ message: Text, checking: Bool = false, failed: Bool = false) -> some View {
        HStack {
            if checking {
                if let uptimeURL {
                    Link(destination: uptimeURL) {
                        Image(systemName: "cellularbars")
                            .padding()
                    }
                }
            } else {
                Menu {
                    Button("Retry", systemImage: "arrow.counterclockwise") {
                        setsManager.getSets()
                    }
                    if let uptimeURL {
                        Link(destination: uptimeURL) {
                            Label("Check uptime", systemImage: "cellularbars")
                        }
                    }
                } label: {
                    Image(systemName: "ellipsis.circle")
                        .padding()
                }
            }

            Spacer()
            message
                .fontWeight(.medium)
                .padding()
                .multilineTextAlignment(.center)
            Spacer()

            Button {
                isDismissed = true
            } label: {
                Image(systemName: "xmark")
                    .padding()
            }
            .accessibilityLabel("Dismiss")
        }
        .background(failed ? Color.red : accent)
        .foregroundStyle(failed ? Color.white : .black)
    }
}

#Preview{
    ContentView()
        .environment(UserManager())
        .environment(LocalSetsManager())
        .environment(SetsManager())
        .environment(RecentSetManager())
        .preferredColorScheme(.dark)
}
