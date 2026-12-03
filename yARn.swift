import ARKit
import AVFoundation
import Photos
import PhotosUI
import RealityKit
import SwiftUI
import UIKit
import UniformTypeIdentifiers
import Vision
import WebKit

private let cobalt = Color("BrandBlue")
private let cream = Color("Sand")
private let ink = Color(red: 0.12549, green: 0.12549, blue: 0.12549)
private let sky = Color("SkyBlue")
private let coral = Color(red: 0.84, green: 0.29, blue: 0.21)
private let logoCoral = Color(red: 254.0 / 255, green: 123.0 / 255, blue: 92.0 / 255)
private let pageContentWidth: CGFloat = 600
private let patternURL = URL(string: "https://stitchnpattern.com/patterns/round-coasters.html#single-crochet-version")!

@main
struct YarnApp: App {
    init() {
        let navigationBar = UINavigationBar.appearance()
        let inlineTitle = UIFontDescriptor.preferredFontDescriptor(withTextStyle: .headline)
        let largeTitle = UIFontDescriptor.preferredFontDescriptor(withTextStyle: .largeTitle)
        navigationBar.titleTextAttributes = [.font: Self.roundedFont(inlineTitle)]
        navigationBar.largeTitleTextAttributes = [
            .font: Self.roundedFont(largeTitle.withSymbolicTraits(.traitBold) ?? largeTitle)
        ]

        let backLabel = UIFontDescriptor.preferredFontDescriptor(withTextStyle: .body)
        UIBarButtonItem.appearance(whenContainedInInstancesOf: [UINavigationBar.self])
            .setTitleTextAttributes([.font: Self.roundedFont(backLabel)], for: .normal)
    }

    var body: some SwiftUI.Scene {
        WindowGroup {
            AppRootView()
                .fontDesign(.rounded)
                .tint(cobalt)
                .preferredColorScheme(.light)
        }
    }

    private static func roundedFont(_ descriptor: UIFontDescriptor) -> UIFont {
        UIFont(descriptor: descriptor.withDesign(.rounded) ?? descriptor, size: 0)
    }
}

private struct AppRootView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var showsLaunchLogo = true

    var body: some View {
        ZStack {
            YarnNavigation()
                .accessibilityHidden(showsLaunchLogo)
                .allowsHitTesting(!showsLaunchLogo)

            if showsLaunchLogo {
                cream.ignoresSafeArea()
                Image("YarnWordmark")
                    .resizable()
                    .scaledToFit()
                    .frame(maxWidth: 360)
                    .padding(.horizontal, 40)
                    .accessibilityLabel("yARn")
            }
        }
        .task {
            do {
                try await Task.sleep(for: .milliseconds(900))
            } catch {
                return
            }
            withAnimation(reduceMotion ? nil : .easeOut(duration: 0.18)) {
                showsLaunchLogo = false
            }
        }
    }
}

private struct YarnTabActiveKey: EnvironmentKey {
    static let defaultValue = true
}

private enum YarnNavigationOverlay: Hashable {
    case project
    case instructions
    case progress
}

private struct YarnNavigationVisibilityKey: EnvironmentKey {
    static let defaultValue: (YarnNavigationOverlay, Bool) -> Void = { _, _ in }
}

private struct YarnReturnHomeKey: EnvironmentKey {
    static let defaultValue: () -> Void = {}
}

extension EnvironmentValues {
    var isYarnTabActive: Bool {
        get { self[YarnTabActiveKey.self] }
        set { self[YarnTabActiveKey.self] = newValue }
    }

    fileprivate var setYarnNavigationHidden: (YarnNavigationOverlay, Bool) -> Void {
        get { self[YarnNavigationVisibilityKey.self] }
        set { self[YarnNavigationVisibilityKey.self] = newValue }
    }

    var returnToYarnHome: () -> Void {
        get { self[YarnReturnHomeKey.self] }
        set { self[YarnReturnHomeKey.self] = newValue }
    }
}

private enum YarnTab: String, CaseIterable {
    case home = "Home"
    case studio = "Simulate"
    case camera = "View in AR"
    case profile = "Me"

    func symbol(selected: Bool) -> String {
        switch self {
        case .home: selected ? "house.fill" : "house"
        case .studio: "point.3.connected.trianglepath.dotted"
        case .camera: "arkit"
        case .profile: selected ? "person.crop.circle.fill" : "person.crop.circle"
        }
    }
}

private struct YarnNavigation: View {
    @Environment(\.verticalSizeClass) private var verticalSizeClass
    @State private var selectedTab: YarnTab = .home
    @State private var navigationOverlays: Set<YarnNavigationOverlay> = []
    @State private var projectNavigationID = UUID()

    var body: some View {
        GeometryReader { window in
            let showsRail = window.size.width >= 740 && verticalSizeClass != .compact
            HStack(spacing: 0) {
                if showsRail && navigationOverlays.isEmpty { rail }
                ZStack {
                    page(.home) { PatternView() }
                    page(.studio) { PatternStudio() }
                    page(.camera) { ExportedARView() }
                    page(.profile) { ProfileView() }
                }
            }
            .safeAreaInset(edge: .bottom, spacing: 0) {
                if !showsRail && navigationOverlays.isEmpty { bottomBar }
            }
        }
        .background(cream)
    }

    private func page<Content: View>(_ tab: YarnTab, @ViewBuilder content: () -> Content) -> some View {
        let isActive = selectedTab == tab
        return NavigationStack { content() }
            .id(tab == .profile ? nil : projectNavigationID)
            .environment(\.isYarnTabActive, isActive)
            .environment(\.returnToYarnHome, returnHome)
            .environment(\.setYarnNavigationHidden, { overlay, hidden in
                guard selectedTab == tab else { return }
                if hidden {
                    navigationOverlays.insert(overlay)
                } else {
                    navigationOverlays.remove(overlay)
                }
            })
            .opacity(isActive ? 1 : 0)
            .allowsHitTesting(isActive)
            .accessibilityHidden(!isActive)
    }

    private func returnHome() {
        navigationOverlays.removeAll()
        selectedTab = .home
        projectNavigationID = UUID()
    }

    private func selectTab(_ tab: YarnTab) {
        guard selectedTab != tab else { return }
        navigationOverlays.removeAll()
        selectedTab = tab
    }

    private var rail: some View {
        VStack(spacing: 16) {
            ForEach(YarnTab.allCases, id: \.self) { tab in
                tabButton(tab)
            }
        }
        .frame(width: 88)
        .frame(maxHeight: .infinity)
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Navigation")
    }

    private var bottomBar: some View {
        let tabs = HStack(spacing: 4) {
            ForEach(YarnTab.allCases, id: \.self) { tab in
                tabButton(tab, floating: true)
            }
        }
        .padding(5)
        .frame(maxWidth: 294)

        return Group {
            if #available(iOS 26, *) {
                tabs.glassEffect(.regular, in: Capsule())
            } else {
                tabs
                    .background(.regularMaterial, in: Capsule())
                    .overlay { Capsule().strokeBorder(.white.opacity(0.75), lineWidth: 1) }
                    .shadow(color: ink.opacity(0.12), radius: 9, y: 3)
            }
        }
        .padding(.horizontal, 16)
        .padding(.bottom, 6)
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Navigation")
    }

    private func tabButton(_ tab: YarnTab, floating: Bool = false) -> some View {
        let selected = selectedTab == tab
        let isCamera = tab == .camera
        return Button {
            selectTab(tab)
        } label: {
            VStack(spacing: 2) {
                Image(systemName: tab.symbol(selected: selected))
                    .font(.system(size: isCamera ? 24 : 21, weight: .semibold))
                    .frame(width: isCamera ? 62 : 46, height: 42)
                    .foregroundStyle(isCamera ? ink : (selected ? cobalt : Color.secondary))
                    .background {
                        if isCamera {
                            Capsule().fill(sky)
                            Capsule().strokeBorder(cobalt, lineWidth: selected ? 2 : 0)
                        } else if selected && !floating {
                            Capsule().fill(cobalt.opacity(0.10))
                        }
                    }
                    .accessibilityHidden(true)
                Text(tab.rawValue)
                    .font(.caption.weight(selected || isCamera ? .semibold : .medium))
                    .foregroundStyle(selected ? cobalt : ink)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
            }
            .frame(minWidth: floating ? 44 : 70, maxWidth: floating ? .infinity : nil, minHeight: 60)
            .background {
                if floating && selected {
                    Capsule().fill(cobalt.opacity(0.10))
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

private struct ProfileView: View {
    @Environment(\.isYarnTabActive) private var isTabActive
    @AppStorage("yarn.profile.displayName") private var displayName = ""
    @FocusState private var editingName: Bool

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                Text("Me")
                    .font(.system(.largeTitle, design: .rounded, weight: .heavy))
                    .accessibilityAddTraits(.isHeader)
                GroupBox {
                    TextField("Display name", text: $displayName)
                        .textContentType(.nickname)
                        .focused($editingName)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
            .foregroundStyle(ink)
            .frame(maxWidth: pageContentWidth, alignment: .leading)
            .padding(32)
            .frame(maxWidth: .infinity, alignment: .center)
        }
        .background(cream)
        .toolbar(.hidden, for: .navigationBar)
        .onChange(of: isTabActive) { _, active in
            if !active { editingName = false }
        }
    }
}

struct PatternView: View {
    private let wordmarkMaxWidth: CGFloat = UIDevice.current.userInterfaceIdiom == .phone ? 128 : 240

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                Image("YarnWordmark")
                    .resizable()
                    .scaledToFit()
                    .frame(maxWidth: wordmarkMaxWidth)
                    .padding(.horizontal, 32)
                    .padding(.vertical, 30)
                    .frame(maxWidth: .infinity)
                    .accessibilityLabel("yARn")
                Text("Pick Your First Project")
                    .font(.system(.largeTitle, design: .rounded, weight: .bold))
                    .accessibilityAddTraits(.isHeader)
                NavigationLink {
                    CoasterProjectView()
                } label: {
                    VStack(alignment: .leading, spacing: 0) {
                        Image("CoasterProjectPhoto")
                            .resizable()
                            .scaledToFit()
                            .frame(maxWidth: .infinity)
                            .accessibilityHidden(true)

                        HStack(alignment: .center, spacing: 16) {
                            VStack(alignment: .leading, spacing: 6) {
                                Text("Round Coaster")
                                    .font(.system(.title2, design: .rounded, weight: .bold))
                                    .foregroundStyle(ink)
                                Text("Learn to crochet in the round")
                                    .font(.subheadline)
                                    .foregroundStyle(.secondary)
                                Label("About 1 hour", systemImage: "clock")
                                    .font(.footnote.weight(.medium))
                                    .foregroundStyle(.secondary)
                                    .padding(.top, 4)
                            }
                            Spacer(minLength: 0)
                            Image(systemName: "arrow.right")
                                .font(.headline.weight(.semibold))
                                .frame(width: 44, height: 44)
                                .foregroundStyle(ink)
                                .background(sky, in: Circle())
                                .accessibilityHidden(true)
                        }
                        .padding(20)
                    }
                    .background(.white)
                    .clipShape(.rect(cornerRadius: 26))
                    .contentShape(.rect(cornerRadius: 26))
                }
                .buttonStyle(.plain)
                .accessibilityHint("Opens the coaster project")
            }
            .foregroundStyle(ink)
            .frame(maxWidth: pageContentWidth, alignment: .leading)
            .padding(32)
            .frame(maxWidth: .infinity, alignment: .center)
        }
        .background(cream)
        .toolbar(.hidden, for: .navigationBar)
    }
}

private struct CoasterProjectView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @Environment(\.setYarnNavigationHidden) private var setNavigationHidden

    private var usesCompactLayout: Bool {
        UIDevice.current.userInterfaceIdiom == .phone || horizontalSizeClass == .compact
    }

    private var horizontalInset: CGFloat { usesCompactLayout ? 24 : 32 }

    var body: some View {
        ZStack(alignment: .top) {
            ScrollView {
                VStack(spacing: 0) {
                    Image("CoasterProjectPhoto")
                        .resizable()
                        .scaledToFit()
                        .frame(maxWidth: .infinity)
                        .accessibilityLabel("Four round crochet coasters in cream, sage, and blue")

                    details
                        .padding(.horizontal, horizontalInset)
                        .padding(.top, 26)
                        .padding(.bottom, 20)
                }
                .frame(maxWidth: .infinity)
            }
            .ignoresSafeArea(.container, edges: .top)

            Button {
                dismiss()
            } label: {
                Image(systemName: "chevron.backward")
                    .font(.system(size: 19, weight: .semibold))
                    .foregroundStyle(ink)
                    .frame(width: 48, height: 48)
                    .background(.regularMaterial, in: Circle())
                    .overlay { Circle().strokeBorder(.white.opacity(0.55), lineWidth: 1) }
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Back to Home")
            .accessibilitySortPriority(1)
            .padding(.horizontal, horizontalInset)
            .padding(.top, 8)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            VStack(spacing: usesCompactLayout ? 8 : 10) {
                Group {
                    NavigationLink {
                        PatternStudio()
                    } label: {
                        Label("Simulate pattern", systemImage: "cube")
                            .font(usesCompactLayout ? .subheadline.weight(.semibold) : .headline)
                            .frame(maxWidth: .infinity, minHeight: usesCompactLayout ? 36 : 44)
                    }
                    .tint(sky)
                }
                NavigationLink {
                    ProgressCheck(plan: .original(using: .original))
                } label: {
                    Label("Start crocheting", systemImage: "arrow.right")
                        .font(usesCompactLayout ? .subheadline.weight(.semibold) : .headline)
                        .frame(maxWidth: .infinity, minHeight: usesCompactLayout ? 36 : 44)
                }
                .tint(logoCoral)
            }
            .buttonStyle(.borderedProminent)
            .buttonBorderShape(.capsule)
            .controlSize(usesCompactLayout ? .regular : .large)
            .foregroundStyle(ink)
            .padding(.horizontal, horizontalInset)
            .padding(.vertical, 10)
            .frame(maxWidth: .infinity)
            .background(.regularMaterial)
        }
        .background(cream.ignoresSafeArea())
        .foregroundStyle(ink)
        .toolbar(.hidden, for: .navigationBar)
        .onAppear { setNavigationHidden(.project, true) }
        .onDisappear { setNavigationHidden(.project, false) }
    }

    private var details: some View {
        VStack(alignment: .leading, spacing: 20) {
            VStack(alignment: .leading, spacing: 8) {
                Text("Round Coaster")
                    .font(.system(.largeTitle, design: .rounded, weight: .bold))
                    .accessibilityAddTraits(.isHeader)
                Label("About 1 hour · About 10 cm across", systemImage: "clock")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }

            let factsLayout = dynamicTypeSize.isAccessibilitySize
                ? AnyLayout(VStackLayout(spacing: 10))
                : AnyLayout(HStackLayout(spacing: 10))
            factsLayout {
                fact("Key stitch", value: "Single crochet")
                fact("Difficulty", value: "Beginner")
            }

            VStack(alignment: .leading, spacing: 12) {
                Text("What you’ll learn")
                    .font(.headline)
                    .accessibilityAddTraits(.isHeader)
                skill("Start with a magic circle")
                skill("Work single crochet in joined rounds")
                skill("Space increases to keep your coaster flat")
            }
            .padding(18)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(sky.opacity(0.15), in: .rect(cornerRadius: 20))

            preparation
            techniqueVideos
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var preparation: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Preparation")
                .font(.title2.bold())
                .accessibilityAddTraits(.isHeader)

            VStack(alignment: .leading, spacing: 14) {
                preparationRow("Yarn", icon: "circle.grid.2x2") {
                    Text("Aran cotton").font(.headline)
                }
                Divider()
                preparationRow("Main colours", icon: "paintpalette") {
                    HStack(spacing: 6) {
                        Circle().fill(Color(uiColor: RoundYarnColor.cream.uiColor))
                        Circle().fill(Color(uiColor: RoundYarnColor.sage.uiColor))
                        Circle().fill(Color(red: 0.43, green: 0.56, blue: 0.66))
                    }
                    .frame(width: 66, height: 18)
                    .accessibilityHidden(true)
                    Text("Cream or sage, with an optional dusty blue edge")
                        .font(.headline)
                    Text("Use any colours you like.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                Divider()
                preparationRow("Hook", icon: "number") {
                    Text("\(CoasterSetup.original.hook, format: .number) mm").font(.headline)
                }
                Divider()
                preparationRow("Tools", icon: "ruler") {
                    Text("Stitch marker, tapestry needle, scissors and metric ruler").font(.headline)
                }
            }
            .padding(18)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(.white.opacity(0.75), in: .rect(cornerRadius: 22))

            Link(destination: patternURL) {
                Label("Read the nine-round pattern", systemImage: "arrow.up.right")
                    .font(.subheadline.weight(.semibold))
                    .frame(minHeight: 44, alignment: .leading)
            }
        }
    }

    private var techniqueVideos: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Key stitches & techniques")
                .font(.title2.bold())
                .accessibilityAddTraits(.isHeader)

            tutorialLink("Magic ring and first stitches",
                         detail: "Green Fox Farms Designs · YouTube",
                         destination: CoasterPattern.magicRingVideoURL)
            tutorialLink("Single crochet in joined rounds",
                         detail: "Jessie At Home · YouTube",
                         destination: CoasterPattern.joinedRoundsVideoURL)

            Text("Start with 6 single crochet stitches (UK double crochet) and add 6 per round. To increase, work 2 single crochets into the same stitch. The starting chain doesn’t count as a stitch. Use the magic ring video to start and the joined-rounds video for the increases.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
    }

    private func preparationRow<Content: View>(_ title: String, icon: String,
                                                @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 7) {
            Label(title, systemImage: icon)
                .font(.subheadline)
                .foregroundStyle(.secondary)
            content()
        }
        .accessibilityElement(children: .combine)
    }

    private func tutorialLink(_ title: String, detail: String, destination: URL) -> some View {
        Link(destination: destination) {
            HStack(spacing: 12) {
                Image(systemName: "play.fill")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(cobalt)
                    .frame(width: 44, height: 44)
                    .background(sky.opacity(0.18), in: .rect(cornerRadius: 12))
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 4) {
                    Text(title).font(.headline).foregroundStyle(ink)
                    Text(detail).font(.subheadline).foregroundStyle(.secondary)
                }
                Spacer(minLength: 0)
                Image(systemName: "arrow.up.right")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(.secondary)
                    .accessibilityHidden(true)
            }
            .padding(12)
            .background(.white.opacity(0.75), in: .rect(cornerRadius: 18))
        }
        .buttonStyle(.plain)
    }

    private func fact(_ title: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(title)
                .font(.subheadline)
                .foregroundStyle(.secondary)
            Text(value).font(.headline)
        }
        .padding(14)
        .frame(maxWidth: .infinity, minHeight: 78, alignment: .topLeading)
        .background(.white.opacity(0.75), in: .rect(cornerRadius: 18))
        .accessibilityElement(children: .combine)
    }

    private func skill(_ title: String) -> some View {
        Label {
            Text(title)
        } icon: {
            Image(systemName: "checkmark.circle.fill")
                .foregroundStyle(cobalt)
                .accessibilityHidden(true)
        }
        .font(.subheadline)
    }
}

private enum CoasterPattern {
    static let originalDiameter = 10.0
    static let originalRounds = 9
    static let diameterRange = 4.0...30.0
    static let roundRange = 2...18
    static let magicCircleURL = URL(string: "https://stitchnpattern.com/crochet-stitches/magic-ring.html")!
    static let magicRingVideoID = "biDTzo6IRiQ"
    static let magicRingVideoURL = URL(string: "https://www.youtube.com/watch?v=\(magicRingVideoID)")!
    static let joinedRoundsVideoURL = URL(string: "https://www.youtube.com/watch?v=djO10vAt50k")!
    private static let stitchesPerRound = 6

    static func stitches(in round: Int) -> Int { round * stitchesPerRound }

    enum Stitch: Equatable {
        case single, increase, decrease

        var parents: Int { self == .decrease ? 2 : 1 }
        var children: Int { self == .increase ? 2 : 1 }
    }

    static func stitchOperations(round: Int, count: Int, previous: Int) -> [Stitch] {
        if round == 1 { return Array(repeating: .single, count: count) }
        if count == stitches(in: round), previous == stitches(in: round - 1) {
            let spacing = round - 1
            let offset = round.isMultiple(of: 2) ? (round - 2) / 2 : round - 2
            return (0..<previous).map { $0 % spacing == offset ? .increase : .single }
        }

        let slots = min(count, previous)
        let changes = abs(count - previous)
        let operation: Stitch = count > previous ? .increase : .decrease
        return (0..<slots).map { slot in
            let before = (slot * changes + slots / 2) / slots
            let after = ((slot + 1) * changes + slots / 2) / slots
            return after == before ? .single : operation
        }
    }

    static func target(from diameter: Double) -> Double {
        min(diameterRange.upperBound, max(diameterRange.lowerBound, (diameter * 10).rounded() / 10))
    }

    static func instructions(for round: Int) -> String {
        switch round {
        case 0:
            return "Make an adjustable yarn loop. Work the first stitches into the loop, then pull the tail to close the centre."
        case 1:
            return "Make a magic ring and chain 1. Work \(stitchesPerRound) single crochet stitches into the ring. Pull it closed."
        case 2:
            return "Chain 1. Work 2 single crochet stitches into each stitch."
        default:
            let between = round - 2
            let group = "\(singleCrochet(inNext: between)), then increase"
            if round.isMultiple(of: 2) {
                let first = between / 2
                return "Chain 1. \(singleCrochet(inNext: first)), then increase. Repeat [\(group)] \(stitchesPerRound - 1) times. \(singleCrochet(inNext: between - first))."
            }
            return "Chain 1. Repeat [\(group)] \(stitchesPerRound) times."
        }
    }

    private static func singleCrochet(inNext count: Int) -> String {
        count == 1 ? "Single crochet in the next stitch" : "Single crochet in each of the next \(count) stitches"
    }
}

private enum CoasterYarn: Int, CaseIterable {
    case lace = 0
    case superFine, fine, light, medium, bulky, superBulky, jumbo

    var label: String { "\(rawValue) – \(guide.name)" }

    var guide: (name: String, description: String, hookRange: String) {
        switch self {
        case .lace:
            ("Lace", "Thread or 2-ply for doilies, delicate edging and lacy shawls.", "1.5–2.25 mm")
        case .superFine:
            ("Super Fine", "Fingering or sock yarn, sometimes labelled 3-ply, for socks and lightweight garments.", "2.25–3.5 mm")
        case .fine:
            ("Fine", "Sport or baby yarn, sometimes labelled 4-ply, for baby clothes and light blankets.", "3.5–4.5 mm")
        case .light:
            ("Light", "DK (double knit) or 8-ply for sweaters and cardigans.", "4.5–5.5 mm")
        case .medium:
            ("Medium", "Worsted, Aran or 10-ply for blankets, hats, bags and amigurumi.", "5.5–6.5 mm")
        case .bulky:
            ("Bulky", "Chunky or 12–14-ply for warm scarves and throws.", "6.5–9 mm")
        case .superBulky:
            ("Super Bulky", "Super chunky or 16-ply for thick blankets and baskets.", "9–15 mm")
        case .jumbo:
            ("Jumbo", "Extra-thick yarn or roving for rugs, poufs and finger crochet.", "15 mm or larger")
        }
    }
}

private struct CoasterSetup: Equatable {
    var yarn: CoasterYarn
    var hook: Double

    static let original = CoasterSetup(yarn: .medium, hook: 4)
    static let hooks: [Double] = [1.5, 1.75, 2, 2.25, 2.5, 2.75, 3, 3.25, 3.5, 3.75, 4, 4.5, 5, 5.5,
                                  6, 6.5, 7, 8, 9, 10, 12, 15, 16, 18, 20]
    static let suggested = [original, CoasterSetup(yarn: .medium, hook: 5), CoasterSetup(yarn: .bulky, hook: 7)]

    // Prototype estimates based on the original 10 cm pattern with illustrative material offsets.
    var diameterPerRound: Double {
        let weightDifference = Double(yarn.rawValue - Self.original.yarn.rawValue)
        let yarnOffset = weightDifference * (weightDifference < 0 ? 1 : 1.5)
        let hookOffset = (hook - Self.original.hook) * 0.8
        return (CoasterPattern.originalDiameter + yarnOffset + hookOffset) / Double(CoasterPattern.originalRounds)
    }
}

private enum RoundYarnColor: String, CaseIterable {
    case cream = "Cream"
    case warmCoral = "Coral"
    case skyBlue = "Sky blue"
    case deepBlue = "Cobalt"
    case sage = "Sage"

    var uiColor: UIColor {
        switch self {
        case .cream: UIColor(red: 0.89, green: 0.78, blue: 0.63, alpha: 1)
        case .warmCoral: UIColor(coral)
        case .skyBlue: UIColor(sky)
        case .deepBlue: UIColor(cobalt)
        case .sage: UIColor(red: 0.49, green: 0.57, blue: 0.39, alpha: 1)
        }
    }
}

private struct CoasterRoundEdit {
    var stitches: Int?
    var color: RoundYarnColor?

    var isEmpty: Bool { stitches == nil && color == nil }
}

private struct CoasterRound: Identifiable, Equatable {
    let number: Int
    let stitches: Int
    let color: RoundYarnColor
    let stitchRange: ClosedRange<Int>

    var id: Int { number }
}

private struct CoasterPlan {
    let setup: CoasterSetup
    let rounds: Int
    let target: Double
    var roundEdits: [Int: CoasterRoundEdit] = [:]

    var estimatedDiameter: Double { diameter(after: rounds) }

    func diameter(after round: Int) -> Double { setup.diameterPerRound * Double(round) }

    var crochetRounds: [CoasterRound] {
        var result: [CoasterRound] = []
        for number in 1...rounds {
            // A joined round can at most double its stitches or combine them in pairs.
            let range = result.last.map { max(3, ($0.stitches + 1) / 2)...min(160, $0.stitches * 2) } ?? 3...24
            let edit = roundEdits[number]
            let requested = edit?.stitches ?? CoasterPattern.stitches(in: number)
            result.append(CoasterRound(number: number,
                                       stitches: min(range.upperBound, max(range.lowerBound, requested)),
                                       color: edit?.color ?? .cream, stitchRange: range))
        }
        return result
    }

    func instructions(for number: Int) -> String {
        let steps = roundInstructions(for: number)
        guard number > 0 else { return steps }
        let instructions = "\(steps) Join with a slip stitch into the first single crochet."
        guard number == rounds else { return instructions }
        let size = estimatedDiameter.formatted(.number.precision(.fractionLength(0...1)))
        return """
        \(instructions)

        Before edging, the coaster should measure about \(size) cm across. For an optional border, chain 1 and work backwards around the circle with one reverse single crochet in each stitch. Slip stitch into the first reverse single crochet. Fasten off with a 15 cm (6 in) tail and weave in the ends.
        """
    }

    private func roundInstructions(for number: Int) -> String {
        guard number > 0 else { return CoasterPattern.instructions(for: number) }
        let patternRounds = crochetRounds
        let current = patternRounds[number - 1].stitches
        let previous = number == 1 ? 0 : patternRounds[number - 2].stitches
        if current == CoasterPattern.stitches(in: number) && previous == CoasterPattern.stitches(in: number - 1) {
            return CoasterPattern.instructions(for: number)
        }
        if number == 1 {
            return "Make a magic ring and chain 1. Work \(current) single crochet stitches into the ring. Pull it closed."
        }
        if current == previous {
            return "Chain 1 and work one single crochet in each stitch."
        }
        let operations = CoasterPattern.stitchOperations(round: number, count: current, previous: previous)
        var runs: [(stitch: CoasterPattern.Stitch, count: Int)] = []
        for stitch in operations {
            if runs.last?.stitch == stitch {
                runs[runs.count - 1].count += 1
            } else {
                runs.append((stitch, 1))
            }
        }
        let sequence = runs.map { run in
            switch run.stitch {
            case .single: run.count == 1 ? "sc" : "\(run.count) sc"
            case .increase: run.count == 1 ? "inc" : "\(run.count) inc"
            case .decrease: run.count == 1 ? "dec" : "\(run.count) dec"
            }
        }.joined(separator: ", ")
        let definition = current > previous
            ? "Inc: work 2 single crochets into the same stitch."
            : "Dec: single crochet the next 2 stitches together."
        return "Chain 1. Work \(sequence). Sc: single crochet in the next stitch. \(definition)"
    }

    var shareSections: [(heading: String?, body: String)] {
        let sizeFormat = FloatingPointFormatStyle<Double>.number.precision(.fractionLength(0...1))
        let overview = """
        Single crochet (US)
        \(setup.yarn.label.replacingOccurrences(of: " – ", with: " - ")) · \(setup.hook.formatted()) mm hook
        Target diameter: \(target.formatted(sizeFormat)) cm
        Estimated diameter after \(rounds) rounds: \(estimatedDiameter.formatted(sizeFormat)) cm
        """
        return [("My Round Coaster Pattern", overview),
                (nil, "The starting chain does not count as a stitch. An increase is 2 single crochets in the same stitch."),
                ("Magic ring", instructions(for: 0))] + crochetRounds.map { round in
            ("Round \(round.number) · \(round.stitches) stitches · \(round.color.rawValue)", instructions(for: round.number))
        }
    }

    var instagramCaption: String {
        let sections = shareSections
        let full = sections.map { [$0.heading, $0.body].compactMap { $0 }.joined(separator: "\n") }
        let caption = full.joined(separator: "\n\n")
        if caption.utf16.count <= 2_200 { return caption }

        let intro = Array(full.prefix(2)) + ["Join each round with a slip stitch into its first single crochet."]
        let roundSummary = crochetRounds.map { "Round \($0.number) · \($0.stitches) stitches · \($0.color.rawValue)" }
        let compactSteps = zip(roundSummary, 1...rounds).map { heading, number in
            "\(heading)\n\(roundInstructions(for: number))"
        }
        let compactCaption = (intro + compactSteps + ["Fasten off with a 15 cm (6 in) tail and weave in the ends."])
            .joined(separator: "\n\n")
        if compactCaption.utf16.count <= 2_200 { return compactCaption }
        return (intro + [roundInstructions(for: 1), roundSummary.joined(separator: "\n")])
            .joined(separator: "\n\n")
    }

    static func original(using setup: CoasterSetup) -> Self {
        .init(setup: setup, rounds: CoasterPattern.originalRounds, target: CoasterPattern.originalDiameter)
    }

    static func fit(target: Double, preferred: CoasterSetup, recommend: Bool) -> Self {
        let setups = recommend ? CoasterSetup.suggested : [preferred]
        let candidates = setups.map { setup in
            let rounds = min(CoasterPattern.roundRange.upperBound, max(CoasterPattern.roundRange.lowerBound,
                             Int((target / setup.diameterPerRound).rounded())))
            return Self(setup: setup, rounds: rounds, target: target)
        }
        // Prefer the current setup when its estimate is within 2 mm of the best candidate.
        func score(_ candidate: Self) -> Double {
            abs(candidate.estimatedDiameter - target) + (candidate.setup == preferred ? 0 : 0.2)
        }
        return candidates.min { first, second in
            return score(first) < score(second)
        }!
    }
}

struct PreviewView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.isYarnTabActive) private var isTabActive
    @Environment(\.setYarnNavigationHidden) private var setNavigationHidden
    @State private var setup = CoasterSetup.original
    @State private var requestedDiameter: Double?
    @State private var recommendSetup = true
    @State private var round = 0
    @State private var roundEdits: [Int: CoasterRoundEdit] = [:]
    @State private var editingRound = 1
    @State private var showsRoundEditor = false
    @State private var placed = false
    @State private var yarnFinish: PreviewYarnFinish = .cotton
    @State private var showsOrbitPreview = false
    @State private var isRouteVisible = false
    @State private var camera = CoasterCamera()
    @State private var isTakingSnapshot = false
    @State private var snapshotFailed = false
    @State private var snapshot: CoasterSnapshot?
    private let useAR: Bool
    private let onCameraClose: (() -> Void)?

    init(startsInAR: Bool = false, onCameraClose: (() -> Void)? = nil) {
        useAR = startsInAR && ARWorldTrackingConfiguration.isSupported
        self.onCameraClose = onCameraClose
    }

    private var isCameraOpen: Bool { useAR && isTabActive && isRouteVisible }
    private var isCameraMode: Bool { useAR || onCameraClose != nil }

    private var plan: CoasterPlan {
        var plan = requestedDiameter.map {
            CoasterPlan.fit(target: $0, preferred: setup, recommend: recommendSetup)
        } ?? .original(using: setup)
        plan.roundEdits = roundEdits
        return plan
    }

    private var showsStitches: Bool { showsRoundEditor || plan.crochetRounds.contains { row in
        row.color != .cream || row.stitches != CoasterPattern.stitches(in: row.number)
    } }

    private var previewDiameter: Double { requestedDiameter ?? plan.estimatedDiameter }

    private func setTarget(_ diameter: Double) {
        requestedDiameter = CoasterPattern.target(from: diameter)
    }

    private func updateSetup(_ updated: CoasterSetup) {
        setup = updated
        recommendSetup = false
    }

    private func resetPattern() {
        setup = .original
        requestedDiameter = nil
        recommendSetup = true
        roundEdits.removeAll()
        yarnFinish = .cotton
        round = 0
        editingRound = 1
    }

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(alignment: .top, spacing: 24) {
                preview.frame(minWidth: 390, minHeight: isCameraOpen ? 0 : 440)
                Group {
                    if isCameraOpen {
                        cameraControlsPanel
                    } else {
                        ScrollView { controls }
                    }
                }
                .frame(width: 290)
            }
            if isCameraOpen {
                GeometryReader { geometry in
                    VStack(spacing: 14) {
                        preview.frame(height: geometry.size.height * 0.47)
                        cameraControlsPanel
                    }
                }
            } else {
                ScrollView {
                    VStack(spacing: 20) {
                        preview.frame(minHeight: 420)
                        controls
                    }
                }
            }
        }
        .scrollBounceBehavior(.basedOnSize)
        .padding([.top, .horizontal], 24)
        .padding(.bottom, isCameraOpen ? 0 : 24)
        .background(cream)
        .navigationTitle("Crochet instructions")
        .toolbar(isCameraMode ? .hidden : .visible, for: .navigationBar)
        .onChange(of: isTabActive && isRouteVisible, initial: true) { _, visible in
            setNavigationHidden(.instructions, visible)
        }
        .onChange(of: plan.rounds) { _, limit in
            round = min(round, limit)
            editingRound = min(editingRound, limit)
        }
        .onChange(of: isTabActive) { _, active in
            if !active { placed = false }
        }
        .onAppear { isRouteVisible = true }
        .onDisappear {
            isRouteVisible = false
            placed = false
            setNavigationHidden(.instructions, false)
        }
        .sheet(isPresented: $showsOrbitPreview) {
            NavigationStack {
                CoasterAR(diameter: previewDiameter, rounds: plan.crochetRounds, finish: yarnFinish,
                          orbit: true, placed: .constant(false), camera: camera, onResize: { _ in })
                    .overlay(alignment: .bottom) {
                        Text("Drag to rotate. Pinch to zoom.")
                            .font(.footnote)
                            .padding(12)
                            .background(.regularMaterial, in: Capsule())
                            .padding()
                            .allowsHitTesting(false)
                    }
                    .navigationTitle("3D coaster")
                    .navigationBarTitleDisplayMode(.inline)
                    .toolbar {
                        ToolbarItem(placement: .confirmationAction) {
                            Button("Done") { showsOrbitPreview = false }
                        }
                    }
            }
        }
        .sheet(item: $snapshot) { snapshot in
            CoasterShareSheet(snapshot: snapshot)
        }
        .alert("Photo couldn’t be captured", isPresented: $snapshotFailed) {
            Button("OK", role: .cancel) {}
        } message: {
            Text("Keep the coaster in view and try again.")
        }
    }

    @ViewBuilder
    private var preview: some View {
        if isCameraOpen {
            CoasterAR(diameter: previewDiameter, rounds: plan.crochetRounds, finish: yarnFinish,
                      placed: $placed, camera: camera, onResize: setTarget)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .overlay(alignment: .top) {
                    HStack(spacing: 8) {
                        closeCameraButton

                        Label("\(previewDiameter, specifier: "%.1f") cm across", systemImage: "ruler")
                            .font(.headline).monospacedDigit()
                            .padding(.horizontal, 16).padding(.vertical, 10)
                            .background(.regularMaterial, in: Capsule())
                            .frame(maxWidth: .infinity)
                            .allowsHitTesting(false)

                        Button {
                            showsOrbitPreview = true
                        } label: {
                            Image(systemName: "cube")
                                .font(.system(size: 18, weight: .semibold))
                                .foregroundStyle(ink)
                                .frame(width: 44, height: 44)
                                .background(.regularMaterial, in: Circle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("Inspect coaster in 3D")
                    }
                    .padding(12)
                }
                .overlay(alignment: .bottom) {
                    Text(placed ? "Drag to move · Pinch to resize · White dots mark 10 cm" : "Move slowly, then tap a flat table")
                        .font(.callout.weight(.semibold))
                        .multilineTextAlignment(.center)
                        .padding(12).background(.regularMaterial, in: Capsule()).padding()
                        .allowsHitTesting(false)
                }
                .clipShape(.rect(cornerRadius: 24))
        } else {
            RoundGuide(round: Binding(get: { min(round, plan.rounds) }, set: { round = $0 }),
                       plan: plan, showsStitches: showsStitches)
                .safeAreaInset(edge: .top, spacing: 8) {
                    if isCameraMode {
                        closeCameraButton.frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
        }
    }

    private var closeCameraButton: some View {
        Button(action: closeCamera) {
            Image(systemName: "xmark")
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(ink)
                .frame(width: 44, height: 44)
                .background(.regularMaterial, in: Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Close camera")
    }

    private func closeCamera() {
        placed = false
        if let onCameraClose {
            onCameraClose()
        } else {
            dismiss()
        }
    }

    private var controls: some View {
        VStack(alignment: .leading, spacing: 18) {
            if isCameraMode {
                roundCoasterTitle
                sizeSummary
                Button(action: resetPattern) {
                    Text("Reset")
                        .foregroundStyle(ink)
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .buttonBorderShape(.capsule)
                .tint(sky)
                .accessibilityLabel("Reset pattern to defaults")
                materialControls
                cameraRoundList
            } else {
                Button {
                    showsRoundEditor.toggle()
                    if showsRoundEditor { round = editingRound }
                } label: {
                    Label(showsRoundEditor ? "Done editing" : "Edit rounds",
                          systemImage: showsRoundEditor ? "checkmark" : "slider.horizontal.3")
                }
                .buttonStyle(.bordered)

                if showsRoundEditor {
                    roundEditor
                } else {
                    roundCoasterTitle
                    sizeSummary
                    materialControls
                }
            }
        }
        .padding(.bottom, 4)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var cameraControlsPanel: some View {
        ViewThatFits(in: .vertical) {
            VStack(spacing: 0) {
                controls
                cameraControlsFooter
            }
            .fixedSize(horizontal: false, vertical: true)

            VStack(spacing: 0) {
                ScrollView { controls }
                cameraControlsFooter
            }
        }
    }

    private var cameraControlsFooter: some View {
        let currentPlan = plan
        return VStack(spacing: 8) {
            NavigationLink {
                ProgressCheck(plan: currentPlan)
            } label: {
                Label("Start crocheting", systemImage: "arrow.right")
                    .frame(maxWidth: .infinity)
                    .foregroundStyle(ink)
            }
            .tint(logoCoral)

            Button {
                takeSnapshot(of: currentPlan)
            } label: {
                Label("Snap and Share", systemImage: "camera")
                    .frame(maxWidth: .infinity)
                    .foregroundStyle(ink)
            }
            .tint(sky)
            .disabled(!placed || isTakingSnapshot)
        }
        .buttonStyle(.borderedProminent)
        .controlSize(.large)
        .padding(.vertical, 12)
        .frame(maxWidth: .infinity)
    }

    private func takeSnapshot(of plan: CoasterPlan) {
        guard placed, !isTakingSnapshot else { return }
        guard let view = camera.view, view.window != nil else {
            placed = false
            return
        }
        isTakingSnapshot = true
        view.snapshot(saveToHDR: false) { photo in
            Task { @MainActor in
                isTakingSnapshot = false
                guard isCameraOpen, camera.view === view else { return }
                guard let photo else {
                    snapshotFailed = true
                    return
                }
                snapshot = CoasterSnapshot(photo: photo, plan: plan)
            }
        }
    }

    private var cameraRoundList: some View {
        let rounds = plan.crochetRounds
        return VStack(alignment: .leading, spacing: 8) {
            Text("Edit rounds").font(.title2.bold())
                .accessibilityAddTraits(.isHeader)
            ForEach(rounds) { row in
                HStack(spacing: 10) {
                    Stepper(value: Binding(get: { row.stitches }, set: { value in
                        updateRound(row.number) { $0.stitches = value }
                    }), in: row.stitchRange) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Round \(row.number)").font(.subheadline.bold())
                            Text("\(row.stitches) stitches")
                                .font(.caption).monospacedDigit().foregroundStyle(.secondary)
                        }
                    }
                    Menu {
                        Picker("Round \(row.number) colour", selection: Binding(get: { row.color }, set: { color in
                            updateRound(row.number) { $0.color = color == .cream ? nil : color }
                        })) {
                            ForEach(RoundYarnColor.allCases, id: \.self) { color in
                                Text(color.rawValue).tag(color)
                            }
                        }
                    } label: {
                        HStack(spacing: 4) {
                            Circle()
                                .fill(Color(uiColor: row.color.uiColor))
                                .overlay { Circle().strokeBorder(.secondary.opacity(0.4)) }
                                .frame(width: 20, height: 20)
                            Image(systemName: "chevron.down").font(.caption2.bold())
                        }
                        .frame(minWidth: 44, minHeight: 44)
                    }
                    .accessibilityLabel("Colour for round \(row.number)")
                    .accessibilityValue(row.color.rawValue)
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 4)
                .background(.white.opacity(0.65), in: .rect(cornerRadius: 14))
            }
        }
    }

    private var roundCoasterTitle: some View {
        Text("Round Coaster").font(.system(.largeTitle, design: .rounded, weight: .heavy))
            .foregroundStyle(ink)
            .accessibilityAddTraits(.isHeader)
    }

    private func resettableHeading(_ title: LocalizedStringKey, resetLabel: LocalizedStringKey,
                                   reset: @escaping () -> Void) -> some View {
        HStack(spacing: 12) {
            Text(title).font(.title2.bold())
                .accessibilityAddTraits(.isHeader)
            if !isCameraMode {
                Spacer(minLength: 0)
                Button(action: reset) {
                    Text("Reset").foregroundStyle(ink)
                }
                .buttonStyle(.borderedProminent)
                .buttonBorderShape(.capsule)
                .tint(sky)
                .accessibilityLabel(resetLabel)
            }
        }
    }

    private var sizeSummary: some View {
        VStack(alignment: .leading, spacing: 8) {
            Stepper(value: Binding(get: { previewDiameter }, set: setTarget),
                    in: CoasterPattern.diameterRange, step: 0.5) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(requestedDiameter == nil ? "Preview size" : "Target size")
                        .font(.subheadline.weight(.semibold))
                    Text("\(previewDiameter, specifier: "%.1f") cm")
                        .font(.title2.bold())
                        .monospacedDigit()
                }
            }
            Text("About \(plan.estimatedDiameter, specifier: "%.1f") cm in \(plan.rounds) rounds")
                .font(.headline)
                .monospacedDigit()
            if requestedDiameter != nil && recommendSetup {
                Text("Yarn and hook suggested for this size.")
                    .font(.footnote).foregroundStyle(.secondary)
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .foregroundStyle(ink)
        .background(sky.opacity(0.20), in: .rect(cornerRadius: 18))
    }

    private var materialControls: some View {
        Group {
            VStack(alignment: .leading, spacing: 8) {
                resettableHeading("Yarn", resetLabel: "Reset yarn weight") {
                    updateSetup(CoasterSetup(yarn: CoasterSetup.original.yarn, hook: plan.setup.hook))
                }
                Picker("Yarn weight", selection: Binding(get: { plan.setup.yarn }, set: { yarn in
                    updateSetup(CoasterSetup(yarn: yarn, hook: plan.setup.hook))
                })) {
                    ForEach(CoasterYarn.allCases, id: \.self) { Text($0.label).tag($0) }
                }
                .pickerStyle(.menu)
                Text(plan.setup.yarn.guide.description)
                    .font(.footnote).foregroundStyle(.secondary)
                if isCameraMode {
                    Picker("Yarn texture", selection: $yarnFinish) {
                        ForEach(PreviewYarnFinish.allCases, id: \.self) { finish in
                            Text(finish.rawValue).tag(finish)
                        }
                    }
                    .pickerStyle(.menu)
                }
            }
            VStack(alignment: .leading, spacing: 8) {
                resettableHeading("Hook", resetLabel: "Reset hook size") {
                    updateSetup(CoasterSetup(yarn: plan.setup.yarn, hook: CoasterSetup.original.hook))
                }
                Picker("Hook size", selection: Binding(get: { plan.setup.hook }, set: { hook in
                    updateSetup(CoasterSetup(yarn: plan.setup.yarn, hook: hook))
                })) {
                    ForEach(CoasterSetup.hooks, id: \.self) { Text("\($0, format: .number) mm").tag($0) }
                }
                .pickerStyle(.menu)
                Text("Typical for this yarn: \(plan.setup.yarn.guide.hookRange)")
                    .font(.footnote).foregroundStyle(.secondary)
            }
            Text("Finished size depends on your tension. Check your work with a ruler as you go.")
                .font(.footnote).foregroundStyle(.secondary)
        }
    }

    private var roundEditor: some View {
        let rounds = plan.crochetRounds
        let selected = rounds[min(editingRound, rounds.count) - 1]
        return VStack(alignment: .leading, spacing: 12) {
            Picker("Round", selection: Binding(get: { selected.number }, set: { editingRound = $0 })) {
                ForEach(rounds) { row in
                    Text("Round \(row.number) · \(row.stitches) stitches").tag(row.number)
                }
            }
            .onChange(of: editingRound) { _, number in
                if !isCameraOpen { round = number }
            }
            Stepper(value: Binding(get: { selected.stitches }, set: { value in
                updateRound(selected.number) { $0.stitches = value }
            }), in: selected.stitchRange) {
                Text("\(selected.stitches) stitches").monospacedDigit()
            }
            if let requested = roundEdits[selected.number]?.stitches, requested != selected.stitches {
                Text("Adjusted to fit the previous round.").font(.caption).foregroundStyle(.secondary)
            }
            Picker("Yarn color", selection: Binding(get: { selected.color }, set: { color in
                updateRound(selected.number) { $0.color = color == .cream ? nil : color }
            })) {
                ForEach(RoundYarnColor.allCases, id: \.self) { color in
                    Label {
                        Text(color.rawValue)
                    } icon: {
                        Image(systemName: "circle.fill").foregroundStyle(Color(uiColor: color.uiColor))
                    }.tag(color)
                }
            }
            Text(plan.instructions(for: selected.number)).font(.footnote)
            Text("The preview shows stitch placement and color. The finished shape can vary.")
                .font(.caption).foregroundStyle(.secondary)
            if roundEdits[selected.number] != nil {
                Button("Reset round") { roundEdits[selected.number] = nil }
                    .font(.footnote)
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.white.opacity(0.65), in: .rect(cornerRadius: 18))
    }

    private func updateRound(_ number: Int, change: (inout CoasterRoundEdit) -> Void) {
        var edit = roundEdits[number] ?? CoasterRoundEdit()
        change(&edit)
        if edit.stitches == CoasterPattern.stitches(in: number) { edit.stitches = nil }
        roundEdits[number] = edit.isEmpty ? nil : edit
    }
}

private struct RoundGuide: View {
    @Binding var round: Int
    let plan: CoasterPlan
    let showsStitches: Bool

    private var title: String { round == 0 ? "Magic circle" : "Round \(round)" }

    // Show conceptual growth. Only the finished diameter comes from the setup estimate.
    private var stageDiameter: Double { plan.diameter(after: round) }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text("Round guide").font(.headline)
                Spacer()
                Button {
                    round -= 1
                } label: {
                    Image(systemName: "chevron.left").frame(width: 44, height: 44)
                }
                .disabled(round == 0)
                .accessibilityLabel("Previous stage")

                Picker("Crochet stage", selection: $round) {
                    Text("Magic circle").tag(0)
                    ForEach(1...plan.rounds, id: \.self) { Text("Round \($0)").tag($0) }
                }
                .pickerStyle(.menu)
                .labelsHidden()

                Button {
                    round += 1
                } label: {
                    Image(systemName: "chevron.right").frame(width: 44, height: 44)
                }
                .disabled(round == plan.rounds)
                .accessibilityLabel("Next stage")
            }

            diagram
                .frame(minHeight: 220)
                .frame(maxHeight: 370)
                .overlay(alignment: .top) {
                    Text(round == 0 ? "Adjustable loop" : "≈ \(stageDiameter.formatted(.number.precision(.fractionLength(1)))) cm across")
                        .font(.subheadline.weight(.semibold)).monospacedDigit()
                        .padding(.horizontal, 12).padding(.vertical, 6)
                        .background(.white, in: Capsule())
                        .padding(.top, 8)
                }
                .overlay(alignment: .bottom) {
                    Text("Dashed outline · \(plan.target, specifier: "%.1f") cm target")
                        .font(.caption).foregroundStyle(.secondary)
                        .padding(.bottom, 8)
                }
                .background(sky.opacity(0.16), in: .rect(cornerRadius: 18))

            HStack(alignment: .firstTextBaseline) {
                Text(title).font(.title3.bold())
                Spacer()
                if round > 0 {
                    Text("\(plan.crochetRounds[round - 1].stitches) stitches").font(.subheadline.weight(.semibold))
                }
            }
            Text(plan.instructions(for: round)).font(.subheadline)
            if round == 0 {
                Link("How to make the loop", destination: CoasterPattern.magicCircleURL)
                    .font(.subheadline.weight(.semibold))
            } else if round < plan.rounds {
                Text("Early-round sizes are illustrative.").font(.caption).foregroundStyle(.secondary)
            }
        }
        .padding(18)
        .background(.white.opacity(0.65), in: .rect(cornerRadius: 24))
    }

    private var diagram: some View {
        Canvas { context, size in
            let centre = CGPoint(x: size.width / 2, y: size.height / 2 + 8)
            let scale = min(size.width - 36, size.height - 70) / (max(plan.target, plan.estimatedDiameter) * 1.08)
            guard scale > 0 else { return }
            let targetRadius = plan.target * scale / 2
            func circle(radius: Double) -> Path {
                Path(ellipseIn: CGRect(x: centre.x - radius, y: centre.y - radius,
                                       width: radius * 2, height: radius * 2))
            }
            if round == 0 {
                context.stroke(circle(radius: targetRadius), with: .color(cobalt.opacity(0.45)),
                               style: StrokeStyle(lineWidth: 1.5, dash: [4, 4]))
                let unit = scale * 0.8
                var loop = Path()
                loop.move(to: CGPoint(x: centre.x + unit * 1.8, y: centre.y + unit * 1.5))
                loop.addCurve(to: CGPoint(x: centre.x - unit * 0.7, y: centre.y - unit),
                              control1: CGPoint(x: centre.x - unit, y: centre.y + unit),
                              control2: CGPoint(x: centre.x - unit * 1.8, y: centre.y))
                loop.addCurve(to: CGPoint(x: centre.x - unit * 2, y: centre.y + unit * 1.2),
                              control1: CGPoint(x: centre.x + unit * 2, y: centre.y - unit * 2.4),
                              control2: CGPoint(x: centre.x + unit * 1.2, y: centre.y + unit * 1.9))
                context.stroke(loop, with: .color(coral), style: StrokeStyle(lineWidth: 4, lineCap: .round))
                return
            }

            let radius = stageDiameter * scale / 2
            let bandWidth = radius / Double(round)
            if showsStitches {
                for row in plan.crochetRounds.prefix(round) {
                    let ringRadius = (Double(row.number) - 0.5) * bandWidth
                    let yarn = Color(uiColor: row.color.uiColor)
                    let marker = min(bandWidth * 0.76, 2 * .pi * ringRadius / Double(row.stitches) * 0.85)
                    for stitch in 0..<row.stitches {
                        let angle = 2 * Double.pi * Double(stitch) / Double(row.stitches)
                        let x = centre.x + cos(angle) * ringRadius
                        let y = centre.y + sin(angle) * ringRadius
                        let dot = Path(ellipseIn: CGRect(x: x - marker / 2, y: y - marker / 2,
                                                        width: marker, height: marker))
                        context.fill(dot, with: .color(yarn))
                    }
                }
            } else {
                context.fill(circle(radius: radius), with: .color(coral.opacity(0.18)))
                for row in 1...round {
                    let color = row == round ? coral : coral.opacity(0.52)
                    context.stroke(circle(radius: bandWidth * Double(row)), with: .color(color),
                                   style: StrokeStyle(lineWidth: row == round ? 3 : 1.5))
                }
            }
            context.stroke(circle(radius: targetRadius), with: .color(cobalt.opacity(0.55)),
                           style: StrokeStyle(lineWidth: 1.5, dash: [4, 4]))

            let y = centre.y - radius - 9
            let left = centre.x - radius
            let right = centre.x + radius
            var ruler = Path()
            ruler.move(to: CGPoint(x: left, y: y))
            ruler.addLine(to: CGPoint(x: right, y: y))
            for x in [left, right] {
                ruler.move(to: CGPoint(x: x, y: y - 4))
                ruler.addLine(to: CGPoint(x: x, y: y + 4))
            }
            context.stroke(ruler, with: .color(cobalt), lineWidth: 1.5)
        }
        .accessibilityHidden(true)
    }
}

@MainActor
private final class CoasterCamera {
    weak var view: ARView?
}

private struct CoasterSnapshot: Identifiable {
    let id = UUID()
    let photo: UIImage
    let pattern: PatternPDF
    let photoAndPattern: PatternPDF
    let instagramCaption: String

    init(photo: UIImage, plan: CoasterPlan) {
        self.photo = photo
        let sections = plan.shareSections
        pattern = PatternPDF(sections: sections)
        photoAndPattern = PatternPDF(sections: sections, photo: photo)
        instagramCaption = plan.instagramCaption
    }
}

private struct PatternPDF: Transferable {
    let data: Data
    let title: String

    static var transferRepresentation: some TransferRepresentation {
        FileRepresentation(exportedContentType: .pdf) { document in
            let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            let file = folder.appendingPathComponent(document.title).appendingPathExtension("pdf")
            try document.data.write(to: file, options: .atomic)
            return SentTransferredFile(file)
        }
    }

    init(sections: [(heading: String?, body: String)], photo: UIImage? = nil) {
        let page = CGRect(x: 0, y: 0, width: 595, height: 842)
        let content = page.insetBy(dx: 42, dy: 40)
        let options: NSStringDrawingOptions = [.usesLineFragmentOrigin, .usesFontLeading]
        let format = UIGraphicsPDFRendererFormat()
        title = photo == nil ? "Round Coaster Pattern" : "Round Coaster Photo and Pattern"
        format.documentInfo = [kCGPDFContextTitle as String: title]

        data = UIGraphicsPDFRenderer(bounds: page, format: format).pdfData { context in
            var pageNumber = 0
            var y = content.minY

            func beginPage() {
                context.beginPage()
                pageNumber += 1
                y = content.minY
                "\(pageNumber)".draw(at: CGPoint(x: content.maxX - 10, y: content.maxY + 12),
                                      withAttributes: [.font: UIFont.systemFont(ofSize: 10),
                                                       .foregroundColor: UIColor.darkGray])
            }

            beginPage()
            for (index, section) in sections.enumerated() {
                let block = NSMutableAttributedString(string: "")
                if let heading = section.heading {
                    block.append(NSAttributedString(string: heading + "\n", attributes: [
                        .font: UIFont.systemFont(ofSize: index == 0 ? 24 : 12.5, weight: .semibold)
                    ]))
                }
                block.append(NSAttributedString(string: section.body, attributes: [
                    .font: UIFont.systemFont(ofSize: 11.5), .foregroundColor: UIColor.black
                ]))
                let height = ceil(block.boundingRect(with: CGSize(width: content.width, height: .greatestFiniteMagnitude),
                                                     options: options, context: nil).height)
                if y + height > content.maxY { beginPage() }
                block.draw(with: CGRect(x: content.minX, y: y, width: content.width, height: height),
                           options: options, context: nil)
                y += height + 7

                if index == 0, let photo, photo.size.width > 0, photo.size.height > 0 {
                    let scale = min(content.width / photo.size.width, 360 / photo.size.height)
                    let width = photo.size.width * scale
                    let height = photo.size.height * scale
                    if y + height > content.maxY { beginPage() }
                    photo.draw(in: CGRect(x: content.midX - width / 2, y: y, width: width, height: height))
                    y += height + 14
                }
            }
        }
    }

    func instagramImages(with photo: UIImage) -> [UIImage]? {
        guard photo.size.width > 0, photo.size.height > 0,
              let provider = CGDataProvider(data: data as CFData), let document = CGPDFDocument(provider),
              document.numberOfPages > 0 else { return nil }

        let size = CGSize(width: 1080, height: 1350)
        let bounds = CGRect(origin: .zero, size: size)
        let format = UIGraphicsImageRendererFormat()
        format.opaque = true
        format.scale = 1
        let renderer = UIGraphicsImageRenderer(size: size, format: format)
        let cover = renderer.image { context in
            UIColor.white.setFill()
            context.fill(bounds)
            let scale = min(size.width / photo.size.width, size.height / photo.size.height)
            let width = photo.size.width * scale
            let height = photo.size.height * scale
            photo.draw(in: CGRect(x: (size.width - width) / 2, y: (size.height - height) / 2,
                                  width: width, height: height))
        }

        var images = [cover]
        for index in 1...document.numberOfPages {
            guard let page = document.page(at: index) else { return nil }
            let pageBounds = page.getBoxRect(.mediaBox).insetBy(dx: 25, dy: 10)
            let scale = min(size.width / pageBounds.width, size.height / pageBounds.height)
            images.append(renderer.image { context in
                UIColor.white.setFill()
                context.fill(bounds)
                let drawing = context.cgContext
                drawing.translateBy(x: (size.width - pageBounds.width * scale) / 2,
                                    y: (size.height + pageBounds.height * scale) / 2)
                drawing.scaleBy(x: scale, y: -scale)
                drawing.translateBy(x: -pageBounds.minX, y: -pageBounds.minY)
                drawing.drawPDFPage(page)
            })
        }
        return images
    }
}

private struct CoasterShareSheet: View {
    let snapshot: CoasterSnapshot
    @Environment(\.dismiss) private var dismiss
    @State private var isPreparing = false
    @State private var readyForInstagram = false
    @State private var saveError: String?

    var body: some View {
        NavigationStack {
            Form {
                let photo = Image(uiImage: snapshot.photo)
                Section {
                    photo.resizable().scaledToFit()
                        .frame(maxWidth: .infinity, maxHeight: 360)
                        .accessibilityLabel("Captured AR coaster on the table")
                    DisclosureGroup {
                        ShareLink(item: snapshot.photoAndPattern,
                                  preview: SharePreview(snapshot.photoAndPattern.title, image: photo)) {
                            Label("Share as PDF", systemImage: "doc")
                        }
                        instagramOption
                    } label: {
                        Label("Share Photo and Pattern", systemImage: "square.and.arrow.up").font(.headline)
                    }
                    ShareLink(item: photo, preview: SharePreview("AR coaster photo", image: photo)) {
                        Label("Share Photo", systemImage: "square.and.arrow.up")
                    }
                    ShareLink(item: snapshot.pattern, preview: SharePreview("Round Coaster Pattern")) {
                        Label("Share Pattern PDF", systemImage: "doc")
                    }
                }
            }
            .scrollContentBackground(.hidden)
            .background(cream)
            .navigationTitle("Snap and Share")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } }
            }
        }
    }

    @ViewBuilder
    private var instagramOption: some View {
        if readyForInstagram {
            Text("Photo and pattern pages saved. In Instagram, select the photo first, then the pattern pages in order, and paste the copied caption.")
                .font(.footnote)
                .foregroundStyle(.secondary)
            Link(destination: URL(string: "https://www.instagram.com/")!) {
                Label("Open Instagram", systemImage: "arrow.up.right")
            }
        } else {
            Button {
                Task { await prepareForInstagram() }
            } label: {
                if isPreparing {
                    ProgressView("Preparing Instagram post…")
                } else {
                    Label("Prepare for Instagram", systemImage: "camera")
                }
            }
            .accessibilityHint("Saves the photo and pattern pages to Photos and copies the caption.")
            .disabled(isPreparing)
        }
        if let saveError {
            Text(saveError)
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
    }

    private func prepareForInstagram() async {
        guard !isPreparing, !readyForInstagram else { return }
        isPreparing = true
        saveError = nil
        defer { isPreparing = false }

        guard await PHPhotoLibrary.requestAuthorization(for: .addOnly) == .authorized else {
            saveError = "Allow Photos access in Settings to save the image for Instagram."
            return
        }

        guard let images = snapshot.pattern.instagramImages(with: snapshot.photo) else {
            saveError = "The pattern images couldn’t be prepared. Try again or share the PDF."
            return
        }

        do {
            try await PHPhotoLibrary.shared().performChanges {
                for image in images {
                    PHAssetChangeRequest.creationRequestForAsset(from: image)
                }
            }
            UIPasteboard.general.string = snapshot.instagramCaption
            readyForInstagram = true
        } catch {
            saveError = "The photo and pattern pages couldn’t be saved. Try again or share the PDF."
        }
    }
}

enum PreviewYarnFinish: String, CaseIterable {
    case cotton = "Matte cotton"
    case mercerized = "Mercerized cotton"
    case tweed = "Tweed"

    var roughness: Float {
        switch self {
        case .cotton: 0.86
        case .mercerized: 0.32
        case .tweed: 0.96
        }
    }
}

private struct CoasterAR: UIViewRepresentable {
    let diameter: Double
    let rounds: [CoasterRound]?
    let finish: PreviewYarnFinish
    var orbit = false
    @Binding var placed: Bool
    let camera: CoasterCamera
    let onResize: (Double) -> Void

    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeUIView(context: Context) -> ARView {
        let view = ARView(frame: .zero, cameraMode: orbit ? .nonAR : .ar, automaticallyConfigureSession: false)
        if orbit {
            context.coordinator.attachOrbit(to: view)
            return view
        }
        let config = ARWorldTrackingConfiguration()
        config.planeDetection = [.horizontal]
        context.coordinator.attach(to: view)
        let tap = UITapGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.place(_:)))
        let pan = UIPanGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.drag(_:)))
        let pinch = UIPinchGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.pinch(_:)))
        pan.maximumNumberOfTouches = 1
        pan.delegate = context.coordinator
        pinch.delegate = context.coordinator
        tap.require(toFail: pan)
        tap.require(toFail: pinch)
        view.addGestureRecognizer(tap)
        view.addGestureRecognizer(pan)
        view.addGestureRecognizer(pinch)
        view.session.run(config)
        return view
    }

    func updateUIView(_ view: ARView, context: Context) {
        context.coordinator.diameter = diameter
        let placement = $placed
        context.coordinator.didPlace = { [camera, weak view] in
            camera.view = view
            placement.wrappedValue = true
        }
        context.coordinator.didResize = onResize
        context.coordinator.updateRounds(rounds, finish: finish)
        context.coordinator.resize()
    }

    static func dismantleUIView(_ view: ARView, coordinator: Coordinator) {
        coordinator.stopGuideUpdates()
        coordinator.cancelRelaxation()
        view.session.pause()
    }

    final class Coordinator: NSObject, UIGestureRecognizerDelegate {
        weak var view: ARView?
        var diameter = CoasterPattern.originalDiameter
        var didPlace: (() -> Void)?
        var didResize: ((Double) -> Void)?
        private var anchor: AnchorEntity?
        private var coasterRoot: Entity?
        private var sizedPreview: Entity?
        private var photoSurface: Entity?
        private var roundSurface: Entity?
        private var roundModels: [Int: ModelEntity] = [:]
        private var renderedRounds: [CoasterRound]?
        private var renderedFinish: PreviewYarnFinish = .cotton
        private var relaxationTask: Task<Void, Never>?
        private let yarnMaterials = YarnMaterials()
        private var dragOffset: SIMD3<Float>?
        private var pinchStartDiameter: Double?
        private let diameterGuide = ARDiameterGuide(frame: .zero)
        private var guideUpdates: CADisplayLink?
        private var orbitCamera: PerspectiveCamera?
        private var orbitAzimuth: Float = 0
        private var orbitElevation: Float = 0.85
        private var orbitZoom: Float = 1
        private lazy var coasterMaterial: UnlitMaterial? = {
            guard let image = UIImage(named: "CoasterTexture")?.cgImage,
                  let texture = try? TextureResource(image: image, options: .init(semantic: .color))
            else { return nil }
            var material = UnlitMaterial(texture: texture)
            material.blending = .transparent(opacity: .init(floatLiteral: 1))
            material.opacityThreshold = 0.15
            return material
        }()

        func attach(to view: ARView) {
            self.view = view
            diameterGuide.frame = view.bounds
            diameterGuide.autoresizingMask = [.flexibleWidth, .flexibleHeight]
            view.addSubview(diameterGuide)
        }

        func attachOrbit(to view: ARView) {
            view.environment.background = .color(UIColor(white: 0.12, alpha: 1))
            let scene = AnchorEntity(world: .zero)
            let camera = PerspectiveCamera()
            camera.camera.fieldOfViewInDegrees = 38
            orbitCamera = camera
            scene.addChild(camera)

            let key = DirectionalLight()
            key.light.intensity = 1_700
            key.look(at: .zero, from: [-0.14, 0.22, 0.18], relativeTo: nil)
            scene.addChild(key)
            let fill = DirectionalLight()
            fill.light.intensity = 650
            fill.look(at: .zero, from: [0.12, -0.15, -0.10], relativeTo: nil)
            scene.addChild(fill)

            let preview = Entity()
            let rounds = Entity()
            let fallback = Entity()
            preview.addChild(rounds)
            preview.addChild(fallback)
            sizedPreview = preview
            roundSurface = rounds
            photoSurface = fallback
            scene.addChild(preview)
            view.scene.addAnchor(scene)

            let pan = UIPanGestureRecognizer(target: self, action: #selector(rotateOrbit(_:)))
            pan.maximumNumberOfTouches = 1
            let pinch = UIPinchGestureRecognizer(target: self, action: #selector(zoomOrbit(_:)))
            view.addGestureRecognizer(pan)
            view.addGestureRecognizer(pinch)
            updateOrbitCamera()
        }

        @objc private func rotateOrbit(_ gesture: UIPanGestureRecognizer) {
            let delta = gesture.translation(in: gesture.view)
            gesture.setTranslation(.zero, in: gesture.view)
            orbitAzimuth -= Float(delta.x) * 0.012
            orbitElevation = min(1.52, max(-1.52, orbitElevation + Float(delta.y) * 0.012))
            updateOrbitCamera()
        }

        @objc private func zoomOrbit(_ gesture: UIPinchGestureRecognizer) {
            orbitZoom = min(2.5, max(0.65, orbitZoom * Float(gesture.scale)))
            gesture.scale = 1
            updateOrbitCamera()
        }

        private func updateOrbitCamera() {
            let distance = Float(diameter / 100) * 1.95 / orbitZoom
            let horizontal = distance * cos(orbitElevation)
            let eye = SIMD3<Float>(horizontal * sin(orbitAzimuth), distance * sin(orbitElevation),
                                   horizontal * cos(orbitAzimuth))
            orbitCamera?.look(at: .zero, from: eye, relativeTo: nil)
        }

        func stopGuideUpdates() {
            guideUpdates?.invalidate()
            guideUpdates = nil
        }

        @objc func place(_ tap: UITapGestureRecognizer) {
            guard let view,
                  let hit = view.raycast(from: tap.location(in: view), allowing: .estimatedPlane, alignment: .horizontal).first
            else { return }
            anchor?.removeFromParent()
            let world = hit.worldTransform.columns.3
            let newAnchor = AnchorEntity(world: SIMD3(world.x, world.y, world.z))
            let camera = view.cameraTransform.translation
            let angle = atan2(camera.x - world.x, camera.z - world.z)
            let root = Entity()
            let preview = Entity()
            preview.orientation = simd_quatf(angle: angle, axis: [0, 1, 0])
            let radius = Float(CoasterPattern.originalDiameter / 200)
            let photo = Entity()
            let rounds = Entity()
            let edgeColor = UIColor(red: 0.81, green: 0.69, blue: 0.54, alpha: 1)
            let coaster = ModelEntity(
                mesh: .generateCylinder(height: 0.003, radius: coasterMaterial == nil ? radius : radius * 0.94),
                materials: [SimpleMaterial(color: edgeColor, isMetallic: false)]
            )
            coaster.position.y = 0.0025
            photo.addChild(coaster)
            if let coasterMaterial {
                let top = ModelEntity(mesh: .generatePlane(width: radius * 2, depth: radius * 2),
                                      materials: [coasterMaterial])
                top.position.y = 0.0042
                photo.addChild(top)
            }
            preview.addChild(photo)
            preview.addChild(rounds)
            root.addChild(preview)
            for index in 0..<36 {
                let angle = Float(index) * 2 * .pi / 36
                let dot = ModelEntity(mesh: .generateSphere(radius: 0.001), materials: [UnlitMaterial(color: .white)])
                dot.position = [cos(angle) * radius, 0.0055, sin(angle) * radius]
                root.addChild(dot)
            }
            newAnchor.addChild(root)
            view.scene.addAnchor(newAnchor)
            anchor = newAnchor
            coasterRoot = root
            sizedPreview = preview
            photoSurface = photo
            roundSurface = rounds
            roundModels.removeAll()
            let activeRounds = renderedRounds
            renderedRounds = nil
            updateRounds(activeRounds, finish: renderedFinish)
            resize()
            if guideUpdates == nil {
                let updates = CADisplayLink(target: self, selector: #selector(updateDiameterGuide))
                updates.add(to: .main, forMode: .common)
                guideUpdates = updates
            }
            didPlace?()
        }

        func resize() {
            let factor = Float(diameter / CoasterPattern.originalDiameter)
            if orbitCamera != nil {
                sizedPreview?.scale = SIMD3(repeating: factor)
                updateOrbitCamera()
            } else {
                sizedPreview?.scale = [factor, 1, factor]
            }
        }

        func cancelRelaxation() {
            relaxationTask?.cancel()
            relaxationTask = nil
        }

        func updateRounds(_ rounds: [CoasterRound]?, finish: PreviewYarnFinish) {
            let previous = renderedRounds
            let finishChanged = finish != renderedFinish
            renderedRounds = rounds
            renderedFinish = finish
            guard let roundSurface, let photoSurface else { return }
            guard let rounds else {
                cancelRelaxation()
                roundSurface.children.removeAll()
                roundModels.removeAll()
                photoSurface.isEnabled = true
                roundSurface.isEnabled = false
                return
            }

            guard previous?.map(\.stitches) != rounds.map(\.stitches) else {
                for row in rounds where finishChanged || previous?[row.number - 1].color != row.color {
                    roundModels[row.number]?.model?.materials = [yarnMaterials.material(row.color.uiColor, finish: finish)]
                }
                return
            }

            cancelRelaxation()
            let cupped = orbitCamera != nil
            relaxationTask = Task { [weak self] in
                let simulation = Task.detached(priority: .userInitiated) {
                    CoasterYarnRelaxation.solve(stitchCounts: rounds.map(\.stitches), cupped: cupped)
                }
                let paths = await withTaskCancellationHandler {
                    await simulation.value
                } onCancel: {
                    simulation.cancel()
                }
                guard !Task.isCancelled, let self, let paths, let current = self.renderedRounds else { return }

                // Swap the finished assembly together so an edit never mixes old and new stitch positions.
                var models: [Int: ModelEntity] = [:]
                for (row, strand) in zip(current, paths) {
                    guard let mesh = try? Self.roundMesh("Round-\(row.number)", strand: strand) else { return }
                    models[row.number] = ModelEntity(mesh: mesh,
                        materials: [self.yarnMaterials.material(row.color.uiColor, finish: self.renderedFinish)])
                }
                roundSurface.children.removeAll()
                for row in current {
                    if let model = models[row.number] { roundSurface.addChild(model) }
                }
                self.roundModels = models
                photoSurface.isEnabled = false
                roundSurface.isEnabled = true
            }
        }

        fileprivate static func roundMesh(_ name: String, strand: YarnRoundMesh) throws -> MeshResource {
            let sides = 12
            let stride = sides + 1
            let ringNormals = (0...sides).map { side in
                let angle = Float(side % sides) * 2 * .pi / Float(sides)
                return SIMD2<Float>(cos(angle), sin(angle))
            }
            let count = strand.rings.count
            var positions: [SIMD3<Float>] = []
            var normals: [SIMD3<Float>] = []
            var uvs: [SIMD2<Float>] = []
            var triangles: [UInt32] = []
            positions.reserveCapacity(count * stride + 2)
            normals.reserveCapacity(count * stride + 2)
            uvs.reserveCapacity(count * stride + 2)
            triangles.reserveCapacity((count - 1) * sides * 6 + sides * 6)

            for (segment, ring) in strand.rings.enumerated() {
                for (side, coordinates) in ringNormals.enumerated() {
                    let normal = ring.normal * coordinates.x + ring.binormal * coordinates.y
                    positions.append(ring.centre + normal * strand.radius)
                    normals.append(normal)
                    uvs.append([ring.textureDistance, Float(side) / Float(sides)])
                    if segment < count - 1 && side < sides {
                        let a = UInt32(segment * stride + side)
                        let c = a + UInt32(stride)
                        triangles.append(contentsOf: [a, a + 1, c, a + 1, c + 1, c])
                    }
                }
            }

            for (segment, isStart) in [(0, true), (count - 1, false)] {
                guard isStart ? strand.startsStrand : strand.endsStrand else { continue }
                let ring = strand.rings[segment]
                let centre = UInt32(positions.count)
                positions.append(ring.centre)
                normals.append(simd_cross(ring.normal, ring.binormal) * (isStart ? -1 : 1))
                uvs.append([ring.textureDistance, 0.5])
                for side in 0..<sides {
                    let a = UInt32(segment * stride + side)
                    triangles.append(contentsOf: isStart ? [centre, a + 1, a] : [centre, a, a + 1])
                }
            }
            var mesh = MeshDescriptor(name: name)
            mesh.positions = MeshBuffers.Positions(positions)
            mesh.normals = MeshBuffers.Normals(normals)
            mesh.textureCoordinates = MeshBuffers.TextureCoordinates(uvs)
            mesh.primitives = .triangles(triangles)
            return try MeshResource.generate(from: [mesh])
        }

        func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer,
                               shouldRecognizeSimultaneouslyWith otherGestureRecognizer: UIGestureRecognizer) -> Bool {
            (gestureRecognizer is UIPanGestureRecognizer && otherGestureRecognizer is UIPinchGestureRecognizer)
                || (gestureRecognizer is UIPinchGestureRecognizer && otherGestureRecognizer is UIPanGestureRecognizer)
        }

        @objc func drag(_ gesture: UIPanGestureRecognizer) {
            guard let view, let root = coasterRoot else { return }
            let location = gesture.location(in: view)
            let centre = root.position(relativeTo: nil)
            let height = centre.y + 0.0042

            switch gesture.state {
            case .began:
                let translation = gesture.translation(in: view)
                let start = CGPoint(x: location.x - translation.x, y: location.y - translation.y)
                guard pinchStartDiameter == nil,
                      let point = touchOnCoaster(at: start, centre: centre) else { return }
                dragOffset = centre - point
                fallthrough
            case .changed:
                guard let dragOffset, let point = pointOnPlane(at: location, height: height) else { return }
                root.setPosition(point + dragOffset, relativeTo: nil)
            default:
                dragOffset = nil
            }
        }

        @objc func pinch(_ gesture: UIPinchGestureRecognizer) {
            switch gesture.state {
            case .began:
                guard let view, let root = coasterRoot,
                      touchOnCoaster(at: gesture.location(in: view), centre: root.position(relativeTo: nil)) != nil
                else { return }
                dragOffset = nil
                pinchStartDiameter = diameter
            case .changed:
                guard let baseline = pinchStartDiameter else { return }
                let newDiameter = CoasterPattern.target(from: baseline * Double(gesture.scale))
                guard newDiameter != diameter else { return }
                diameter = newDiameter
                resize()
                didResize?(newDiameter)
            default:
                pinchStartDiameter = nil
            }
        }

        private func touchOnCoaster(at location: CGPoint, centre: SIMD3<Float>) -> SIMD3<Float>? {
            guard let point = pointOnPlane(at: location, height: centre.y + 0.0042) else { return nil }
            let offset = point - centre
            return hypot(offset.x, offset.z) <= Float(diameter / 200) + 0.015 ? point : nil
        }

        private func pointOnPlane(at location: CGPoint, height: Float) -> SIMD3<Float>? {
            guard let ray = view?.ray(through: location), abs(ray.direction.y) > 0.001 else { return nil }
            let distance = (height - ray.origin.y) / ray.direction.y
            return distance > 0 ? ray.origin + ray.direction * distance : nil
        }

        @objc private func updateDiameterGuide() {
            let radius = Float(CoasterPattern.originalDiameter / 200)
            let z = radius + 0.011
            guard let view, let preview = sizedPreview,
                  let left = view.project(preview.convert(position: [-radius, 0.003, z], to: nil)),
                  let right = view.project(preview.convert(position: [radius, 0.003, z], to: nil))
            else {
                diameterGuide.isHidden = true
                return
            }
            diameterGuide.update(from: left, to: right, diameter: diameter,
                                 cameraFrame: view.session.currentFrame)
        }
    }
}

struct YarnRoundMesh: Sendable {
    struct Ring: Sendable {
        let centre: SIMD3<Float>
        let normal: SIMD3<Float>
        let binormal: SIMD3<Float>
        let textureDistance: Float
    }

    let rings: [Ring]
    let radius: Float
    let startsStrand: Bool
    let endsStrand: Bool
}

enum CoasterYarnRelaxation {
    typealias Point = SIMD3<Float>
    private static let yarnRadius: Float = 0.21
    private static let diameter = 2 * yarnRadius
    private static let up: Point = [0, 1, 0]

    struct Link {
        let a: Int
        let b: Int
    }

    private struct Cell: Hashable {
        let x: Int
        let z: Int
    }

    struct Strand {
        var points: [Point] = []
        var attachments: [Link] = []
        var crownNeighbors: [Link] = []
        var roundRanges: [ClosedRange<Int>] = []

        // Resample the working yarn in order. Control-point indices remain available for attachments.
        mutating func append(_ knots: [Point]) -> [Int] {
            guard let first = knots.first else { return [] }
            if points.isEmpty { points.append(first) }
            var controls = knots
            if let tip = points.last, simd_distance_squared(tip, first) > 1e-8 {
                controls.insert(tip, at: 0)
            }
            var indices = [points.count - 1]
            for i in 0..<(controls.count - 1) {
                let b = controls[i]
                let c = controls[i + 1]
                let a = i > 0 ? controls[i - 1] : b + (b - c)
                let d = i + 2 < controls.count ? controls[i + 2] : c + (c - b)
                let steps = max(1, Int(ceil(simd_distance(b, c) / 0.22)))
                let linear = c - a
                let quadratic = 2 * a - 5 * b + 4 * c - d
                let cubic = -a + 3 * b - 3 * c + d
                for j in 1...steps {
                    let t = Float(j) / Float(steps)
                    points.append(j == steps ? c : b + 0.5 * t * (linear + t * (quadratic + t * cubic)))
                }
                indices.append(points.count - 1)
            }
            return Array(indices.suffix(knots.count))
        }
    }

    private struct Crown {
        let centre: Point
        let outward: Point
        let tangent: Point
        let sample: Int
    }

    static func solve(stitchCounts: [Int], cupped: Bool) -> [YarnRoundMesh]? {
        guard !stitchCounts.isEmpty else { return [] }
        var strand = Strand()
        let outerRadius = Float(stitchCounts.count)
        let bandInMetres = Float(CoasterPattern.originalDiameter / 200) / outerRadius
        let rise: (Float) -> Float = { cupped ? 0.18 * $0 * $0 / outerRadius : 0 }

        // The yarn starts with the magic ring, then continues into the first round.
        let foundationCount = max(12, stitchCounts[0])
        let foundationRadius: Float = 0.30
        let foundation = (0...foundationCount).map { index -> Point in
            let angle = Float(index) / Float(foundationCount) * 2 * .pi - 0.22
            let endLift = max(0, 1 - Float(foundationCount - index) / 3)
            let height = 0.49 + diameter * endLift
            return [foundationRadius * cos(angle), height, foundationRadius * sin(angle)]
        }
        let foundationSamples = strand.append(foundation)
        let foundationCrowns = foundation.dropLast().enumerated().map { index, point in
            let outward = simd_normalize(Point(point.x, 0, point.z))
            let tangent = simd_cross(outward, up)
            return Crown(centre: point, outward: outward, tangent: tangent, sample: foundationSamples[index])
        }
        var parents: [Crown] = []

        for (index, count) in stitchCounts.enumerated() {
            guard !Task.isCancelled else { return nil }
            let round = index + 1
            let start = index == 0 ? 0 : strand.points.count - 1
            let radius = Float(index) + 0.52
            let pitch = 2 * Float.pi * radius / Float(count)
            let width = min(0.76, pitch * 0.48)
            let operations = CoasterPattern.stitchOperations(round: round, count: count, previous: parents.count)
            var child = 0
            var parent = 0
            var crowns: [Crown] = []
            var shoulders: [(leading: Int, trailing: Int)] = []

            for operation in operations {
                for sibling in 0..<operation.children {
                    let angle = Float(child) * 2 * .pi / Float(count)
                    let outward: Point = [cos(angle), 0, sin(angle)]
                    let tangent = simd_cross(outward, up)
                    func local(_ radial: Float, _ height: Float, _ across: Float) -> Point {
                        let r = radius + radial
                        return outward * r + up * (height + rise(r)) + tangent * across
                    }

                    var knots = [local(-0.04, 0.55, -width)]
                    if child == 0 {
                        // Turning chain lifts the working yarn from the previous round's join.
                        knots.insert(local(-0.20, 0.74, -width * 0.9), at: 0)
                    }
                    var contacts: [(knot: Int, parentSample: Int)] = []
                    let occupied = index == 0
                        ? [foundationCrowns[child * foundationCount / count]]
                        : Array(parents[parent..<(parent + operation.parents)])

                    for crown in occupied {
                        // Siblings enter the same stitch on opposite sides of its crown.
                        let separation: Float = operation == .increase ? (sibling == 0 ? -0.15 : 0.15) : 0
                        let centre = crown.centre + crown.tangent * separation
                        let reach: Float = index == 0 ? 0.22 : 0.36
                        knots.append(centre + crown.outward * reach + up * 0.33)
                        knots.append(centre - crown.outward * reach + up * 0.31)
                        knots.append(centre - crown.outward * reach + up * 0.03)
                        contacts.append((knots.count - 1, crown.sample))
                        let under: Float = index == 0 ? 0.19 : max(yarnRadius, centre.y - 0.33)
                        knots.append(crown.outward * 0.02 + Point(centre.x, under, centre.z))
                        contacts.append((knots.count - 1, crown.sample))
                    }

                    // Put both shoulders on the outer rail so the visible crown spans the stitch.
                    let leading = knots.count
                    knots.append(local(0.22, 0.48, -width * 0.72))
                    let crownIndex = knots.count
                    let crownCentre = local(0.28, 0.51, 0)
                    knots.append(crownCentre)
                    let trailing = knots.count
                    knots.append(local(0.22, 0.48, width * 0.72))
                    knots.append(local(0.03, 0.41, width))
                    let controls = strand.append(knots)
                    shoulders.append((controls[leading], controls[trailing]))
                    for contact in contacts {
                        strand.attachments.append(Link(a: controls[contact.knot], b: contact.parentSample))
                    }
                    crowns.append(Crown(centre: crownCentre, outward: outward, tangent: tangent,
                                        sample: controls[crownIndex]))
                    child += 1
                }
                parent += operation.parents
            }

            guard let first = crowns.first, let last = crowns.last else { return nil }
            for stitch in shoulders.indices {
                let next = (stitch + 1) % shoulders.count
                strand.crownNeighbors.append(Link(a: shoulders[stitch].trailing, b: shoulders[next].leading))
            }
            // Close the joined round at the first stitch and carry the working loop onward.
            let join = strand.append([
                last.centre + last.tangent * width * 0.90 + up * 0.10,
                first.centre - first.tangent * width * 0.50 + up * 0.36,
                first.centre + first.outward * 0.30 + up * 0.16,
                first.centre + first.outward * 0.15 - up * 0.20,
            ])
            strand.attachments.append(Link(a: join[2], b: first.sample))
            strand.roundRanges.append(start...(strand.points.count - 1))
            parents = crowns
        }

        guard let relaxed = relax(strand) else { return nil }
        let rings = makeRings(relaxed, scale: bandInMetres)
        return strand.roundRanges.enumerated().map { index, range in
            YarnRoundMesh(rings: Array(rings[range]), radius: yarnRadius * bandInMetres,
                          startsStrand: index == 0, endsStrand: index == strand.roundRanges.count - 1)
        }
    }

    static func relax(_ strand: Strand, floorHeight: Float? = yarnRadius,
                      contactRadius: Float = yarnRadius) -> [Point]? {
        let diameter = 2 * contactRadius
        let rest = strand.points
        var points = rest
        let lastSegment = points.count - 2
        let lengths = (0...lastSegment).map { simd_distance(rest[$0], rest[$0 + 1]) }
        let bends = (0..<lastSegment).map { simd_distance(rest[$0], rest[$0 + 2]) }
        var arc: [Float] = [0]
        for length in lengths { arc.append(arc[arc.count - 1] + length) }

        for _ in 0..<12 {
            guard !Task.isCancelled else { return nil }
            for i in points.indices { points[i] += (rest[i] - points[i]) * 0.09 }
            for i in 0...lastSegment {
                project(i, i + 1, length: lengths[i], stiffness: 0.86, points: &points)
            }
            for i in 0..<lastSegment {
                project(i, i + 2, length: bends[i], stiffness: 0.20, points: &points)
            }
            for link in strand.attachments {
                let target = max(diameter * 1.02, min(diameter * 1.2, simd_distance(rest[link.a], rest[link.b])))
                project(link.a, link.b, length: target, stiffness: 0.25, points: &points)
            }
            for link in strand.crownNeighbors {
                // Snug adjacent crowns without forcing a wide or sparse round to collapse.
                let restGap = simd_distance(rest[link.a], rest[link.b])
                let target = max(diameter * 1.05, restGap * 0.68)
                if simd_distance_squared(points[link.a], points[link.b]) > target * target {
                    project(link.a, link.b, length: target, stiffness: 0.38, points: &points)
                }
            }
            if !resolveContacts(points: &points, rest: rest, arc: arc, radius: contactRadius) { return nil }
            if let floorHeight { for i in points.indices { points[i].y = max(points[i].y, floorHeight) } }
        }
        return points
    }

    private static func project(_ a: Int, _ b: Int, length: Float, stiffness: Float, points: inout [Point]) {
        let delta = points[b] - points[a]
        let distance = simd_length(delta)
        guard distance > 1e-5 else { return }
        let correction = delta * ((distance - length) / distance * stiffness * 0.5)
        points[a] += correction
        points[b] -= correction
    }

    private static func resolveContacts(points: inout [Point], rest: [Point], arc: [Float], radius: Float) -> Bool {
        let diameter = 2 * radius
        let cellSize: Float = 0.65
        let count = points.count - 1
        func bounds(_ a: Point, _ b: Point) -> (low: Cell, high: Cell) {
            let low = simd_min(a, b) - Point(repeating: radius)
            let high = simd_max(a, b) + Point(repeating: radius)
            return (Cell(x: Int(floor(low.x / cellSize)), z: Int(floor(low.z / cellSize))),
                    Cell(x: Int(floor(high.x / cellSize)), z: Int(floor(high.z / cellSize))))
        }
        let boxes = (0..<count).map { bounds(points[$0], points[$0 + 1]) }
        var cells: [Cell: [Int]] = [:]
        for (i, box) in boxes.enumerated() {
            for x in box.low.x...box.high.x {
                for z in box.low.z...box.high.z {
                    cells[Cell(x: x, z: z), default: []].append(i)
                }
            }
        }

        for (i, box) in boxes.enumerated() {
            if i.isMultiple(of: 1024), Task.isCancelled { return false }
            for x in box.low.x...box.high.x {
                for z in box.low.z...box.high.z {
                    guard let neighbors = cells[Cell(x: x, z: z)] else { continue }
                    for j in neighbors where j > i + 1 {
                        // Process each pair once, in the first cell common to both segment bounds.
                        guard x == max(box.low.x, boxes[j].low.x),
                              z == max(box.low.z, boxes[j].low.z),
                              arc[j] - arc[i + 1] > diameter * 1.45 else { continue }
                        separate(i, j, points: &points, rest: rest, diameter: diameter)
                    }
                }
            }
        }
        return true
    }

    private static func separate(_ i: Int, _ j: Int, points: inout [Point], rest: [Point], diameter: Float) {
        let a = points[i]
        let b = points[j]
        let edgeA = points[i + 1] - a
        let edgeB = points[j + 1] - b
        let offset = a - b
        let aa = max(simd_dot(edgeA, edgeA), 1e-8)
        let bb = max(simd_dot(edgeB, edgeB), 1e-8)
        let ab = simd_dot(edgeA, edgeB)
        let ad = simd_dot(edgeA, offset)
        let bd = simd_dot(edgeB, offset)
        let determinant = aa * bb - ab * ab
        let clamp: (Float) -> Float = { min(1, max(0, $0)) }
        var s: Float = determinant > 1e-8 ? clamp((ab * bd - ad * bb) / determinant) : 0
        var t = (ab * s + bd) / bb
        if t < 0 || t > 1 {
            t = clamp(t)
            s = clamp((ab * t - ad) / aa)
        }
        let delta = (a + edgeA * s) - (b + edgeB * t)
        let distanceSquared = simd_length_squared(delta)
        guard distanceSquared < diameter * diameter else { return }
        let distance = sqrt(distanceSquared)
        let restOffset = simd_mix(rest[i], rest[i + 1], Point(repeating: s))
                       - simd_mix(rest[j], rest[j + 1], Point(repeating: t))
        let preferred = simd_length_squared(restOffset) > 1e-8 ? simd_normalize(restOffset) : up
        let direction = distance > 1e-5 ? delta / distance : preferred
        let u = 1 - s
        let v = 1 - t
        let weights = u * u + s * s + v * v + t * t
        let correction = direction * ((diameter - distance) * 0.72 / weights)
        points[i] += correction * u
        points[i + 1] += correction * s
        points[j] -= correction * v
        points[j + 1] -= correction * t
    }

    static func makeRings(_ points: [Point], scale: Float) -> [YarnRoundMesh.Ring] {
        var normal: Point = [1, 0, 0]
        var previousTangent: Point?
        var length: Float = 0
        return points.indices.map { i in
            let before = points[max(0, i - 1)]
            let after = points[min(points.count - 1, i + 1)]
            let delta = after - before
            let tangent = simd_length_squared(delta) > 1e-8 ? simd_normalize(delta)
                : (previousTangent ?? Point(0, 0, 1))
            if let previousTangent {
                let axis = simd_cross(previousTangent, tangent)
                let sine = simd_length(axis)
                if sine > 1e-5 {
                    let angle = atan2(sine, simd_dot(previousTangent, tangent))
                    normal = simd_quatf(angle: angle, axis: axis / sine).act(normal)
                }
                length += simd_distance(before, points[i])
            }
            previousTangent = tangent
            let transverse = normal - tangent * simd_dot(tangent, normal)
            let fallback = abs(tangent.y) < 0.9 ? up : Point(1, 0, 0)
            normal = simd_length_squared(transverse) > 1e-8 ? simd_normalize(transverse)
                : simd_normalize(simd_cross(fallback, tangent))
            return YarnRoundMesh.Ring(centre: points[i] * scale, normal: normal,
                                      binormal: simd_cross(tangent, normal), textureDistance: length / 2.5)
        }
    }
}

private final class ARDiameterGuide: UIView {
    private let outline = CAShapeLayer()
    private let line = CAShapeLayer()
    private let sizeLabel = UILabel()
    private var lastSampleTime = -Double.infinity
    private var usesWhite = true

    override init(frame: CGRect) {
        super.init(frame: frame)
        isUserInteractionEnabled = false
        accessibilityElementsHidden = true // The camera header exposes the same measurement to VoiceOver.
        isHidden = true
        clipsToBounds = true

        for stroke in [outline, line] {
            stroke.fillColor = nil
            stroke.lineCap = .round
            layer.addSublayer(stroke)
        }
        outline.lineWidth = 6
        line.lineWidth = 2.5
        sizeLabel.font = UIFontMetrics(forTextStyle: .subheadline)
            .scaledFont(for: .monospacedDigitSystemFont(ofSize: 15, weight: .semibold))
        sizeLabel.adjustsFontForContentSizeCategory = true
        sizeLabel.adjustsFontSizeToFitWidth = true
        sizeLabel.textAlignment = .center
        sizeLabel.layer.borderWidth = 1
        sizeLabel.layer.masksToBounds = true
        addSubview(sizeLabel)
        applyContrast()
    }

    required init?(coder: NSCoder) { nil }

    func update(from start: CGPoint, to end: CGPoint, diameter: Double, cameraFrame: ARFrame?) {
        let delta = CGPoint(x: end.x - start.x, y: end.y - start.y)
        let length = hypot(delta.x, delta.y)
        guard length.isFinite, length > 1, !bounds.isEmpty else {
            isHidden = true
            return
        }
        let path = CGMutablePath()
        path.move(to: start)
        path.addLine(to: end)
        let normal = CGPoint(x: -delta.y / length, y: delta.x / length)
        let tick = CGPoint(x: normal.x * 5, y: normal.y * 5)
        for endpoint in [start, end] {
            path.move(to: CGPoint(x: endpoint.x - tick.x, y: endpoint.y - tick.y))
            path.addLine(to: CGPoint(x: endpoint.x + tick.x, y: endpoint.y + tick.y))
        }
        guard bounds.intersects(path.boundingBoxOfPath.insetBy(dx: -3, dy: -3)) else {
            isHidden = true
            return
        }
        isHidden = false

        let midpoint = CGPoint(x: start.x + delta.x / 2, y: start.y + delta.y / 2)
        let measurement = "\(diameter.formatted(.number.precision(.fractionLength(0...1)))) cm"
        if sizeLabel.text != measurement { sizeLabel.text = measurement }
        let labelSize = sizeLabel.intrinsicContentSize
        let width = min(labelSize.width + 20, bounds.width)
        let height = min(labelSize.height + 10, bounds.height)
        let distance = abs(normal.x) * width / 2 + abs(normal.y) * height / 2 + 8
        let offset = normal.y < 0 ? -distance : distance
        var labelFrame = CGRect(x: midpoint.x + normal.x * offset - width / 2,
                                y: midpoint.y + normal.y * offset - height / 2,
                                width: width, height: height)
        if !bounds.contains(labelFrame) {
            labelFrame = labelFrame.offsetBy(dx: -2 * normal.x * offset, dy: -2 * normal.y * offset)
        }
        labelFrame.origin.x = min(max(labelFrame.minX, 0), bounds.width - width)
        labelFrame.origin.y = min(max(labelFrame.minY, 0), bounds.height - height)

        CATransaction.begin()
        CATransaction.setDisableActions(true)
        outline.path = path
        line.path = path
        sizeLabel.frame = labelFrame
        sizeLabel.layer.cornerRadius = height / 2
        if let cameraFrame, cameraFrame.timestamp - lastSampleTime >= 0.1 {
            lastSampleTime = cameraFrame.timestamp
            let samples = [0.1, 0.3, 0.5, 0.7, 0.9].map { fraction in
                CGPoint(x: start.x + delta.x * fraction, y: start.y + delta.y * fraction)
            } + [sizeLabel.center]
            if let brightness = cameraBrightness(in: cameraFrame, at: samples) {
                // A small dead band keeps the palette steady near the black/white crossover.
                let prefersWhite = brightness < (usesWhite ? 0.49 : 0.43)
                if prefersWhite != usesWhite {
                    usesWhite = prefersWhite
                    applyContrast()
                }
            }
        }
        CATransaction.commit()
    }

    private func applyContrast() {
        // Opaque opposites keep the text and inner line at 21:1 even over mixed camera detail.
        let foreground: UIColor = usesWhite ? .white : .black
        let backing: UIColor = usesWhite ? .black : .white
        line.strokeColor = foreground.cgColor
        outline.strokeColor = backing.cgColor
        sizeLabel.textColor = foreground
        sizeLabel.backgroundColor = backing
        sizeLabel.layer.borderColor = foreground.cgColor
    }

    private func cameraBrightness(in frame: ARFrame, at points: [CGPoint]) -> Double? {
        guard let orientation = window?.windowScene?.interfaceOrientation, orientation != .unknown else { return nil }
        let viewToImage = frame.displayTransform(for: orientation, viewportSize: bounds.size).inverted()
        let buffer = frame.capturedImage
        let format = CVPixelBufferGetPixelFormatType(buffer)
        let videoRange = format == kCVPixelFormatType_420YpCbCr8BiPlanarVideoRange
        guard (videoRange || format == kCVPixelFormatType_420YpCbCr8BiPlanarFullRange),
              CVPixelBufferLockBaseAddress(buffer, .readOnly) == kCVReturnSuccess else { return nil }
        defer { CVPixelBufferUnlockBaseAddress(buffer, .readOnly) }
        guard let base = CVPixelBufferGetBaseAddressOfPlane(buffer, 0) else { return nil }
        let pixels = base.assumingMemoryBound(to: UInt8.self)
        let width = CVPixelBufferGetWidthOfPlane(buffer, 0)
        let height = CVPixelBufferGetHeightOfPlane(buffer, 0)
        let stride = CVPixelBufferGetBytesPerRowOfPlane(buffer, 0)
        let values = points.compactMap { point -> Double? in
            guard bounds.contains(point) else { return nil }
            let image = CGPoint(x: point.x / bounds.width, y: point.y / bounds.height).applying(viewToImage)
            guard (0..<1).contains(image.x), (0..<1).contains(image.y) else { return nil }
            let value = Double(pixels[Int(image.y * CGFloat(height)) * stride + Int(image.x * CGFloat(width))])
            return videoRange ? (value - 16) / 219 : value / 255
        }
        guard !values.isEmpty else { return nil }
        return values.reduce(0, +) / Double(values.count)
    }
}

private struct ProgressCheck: View {
    let plan: CoasterPlan
    @Environment(\.returnToYarnHome) private var returnHome
    @Environment(\.setYarnNavigationHidden) private var setNavigationHidden
    @State private var completedRounds: Set<Int> = []
    @State private var stitches = ""
    @State private var liesFlat = true
    @State private var measurements: [Int: Double] = [:]
    @State private var photo: UIImage?
    @State private var selectedPhoto: PhotosPickerItem?
    @State private var showingARMeasurement = false
    @State private var arStoppingRound: Int?
    @State private var photoError = false
    @State private var videoLoadFailed = false

    private var round: Int { completedRounds.max() ?? 1 }
    private var diameter: Double? { completedRounds.isEmpty ? nil : measurements[round] }
    private var currentRound: CoasterRound { plan.crochetRounds[round - 1] }
    private var forecast: Double? {
        guard let baseline = measurements[2], let current = diameter,
              round > 2, round < plan.rounds, current > baseline else { return nil }
        return current + (current - baseline) / Double(round - 2) * Double(plan.rounds - round)
    }

    private var advice: String {
        if round == 1 {
            return completedRounds.contains(1)
                ? "Work round 2, then measure your coaster."
                : "Work round 1 into the magic ring and tick it off when you’re done."
        }
        guard let count = Int(stitches) else { return "Count from your stitch marker to get your next step." }
        if count != currentRound.stitches {
            return "Recount from the stitch marker. Round \(round) should have \(currentRound.stitches) stitches. Check the round instructions before continuing."
        }
        if !liesFlat { return "Check the increases and lay the coaster flat before measuring." }
        guard let diameter else { return "Measure your coaster to see how close you are to your target." }
        if round == plan.rounds {
            let difference = abs(diameter - plan.target)
            if difference <= 0.5 { return "You reached your target within 0.5 cm." }
            return "You finished about \(difference.formatted(.number.precision(.fractionLength(1)))) cm \(diameter < plan.target ? "under" : "over") the target."
        }
        if diameter >= plan.target - 0.5 {
            return "Compare your current size with the target ring. You can stop here or continue with the pattern."
        }
        return "Follow round \(round + 1) in the pattern and measure again when it’s complete."
    }

    private func remainingRoundsMessage(for diameter: Double, after round: Int) -> String {
        let gap = plan.target - diameter
        if gap < -0.5 { return "Already past the target size." }
        if gap <= 0.5 { return "Within 0.5 cm of the target size." }

        guard let count = additionalRoundsNeeded(for: diameter, after: round) else {
            return "Measure again after the next round to estimate how many remain."
        }
        return count == 1 ? "About 1 more round to reach the target." : "About \(count) more rounds to reach the target."
    }

    private func additionalRoundsNeeded(for diameter: Double, after round: Int) -> Int? {
        let gap = plan.target - diameter
        guard gap > 0.5 else { return 0 }

        let previousRound = measurements.keys.filter { $0 < round }.max()
        let measuredGrowth = previousRound.flatMap { previous in
            measurements[previous].map { (diameter - $0) / Double(round - previous) }
        }
        let averageGrowth = diameter / Double(round)
        // Ignore very small changes between taps that are likely measurement noise.
        let growth = measuredGrowth.flatMap { $0 >= averageGrowth / 4 ? $0 : nil } ?? averageGrowth
        guard let count = Int(exactly: (gap / growth).rounded(.up)), count > 0 else { return nil }
        return count
    }

    private var overview: some View {
        Section {
            HStack(alignment: .top, spacing: 12) {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Your poster").font(.headline).accessibilityAddTraits(.isHeader)
                    Text("Target \(plan.target, specifier: "%.1f") cm")
                        .font(.title2.bold())
                    Text("Estimated \(plan.estimatedDiameter, specifier: "%.1f") cm after \(plan.rounds) rounds")
                        .monospacedDigit().foregroundStyle(.secondary)
                    Text("\(plan.setup.yarn.label) · \(plan.setup.hook, format: .number) mm hook")
                        .foregroundStyle(.secondary)
                    Text(advice)
                }
                .frame(minWidth: 0, maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                .padding(12)
                .background(.background, in: .rect(cornerRadius: 14))

                measurementPanel
                    .frame(minWidth: 0, maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                    .padding(12)
                    .background(.background, in: .rect(cornerRadius: 14))
            }
            .fixedSize(horizontal: false, vertical: true)
            .font(.subheadline)
            .listRowInsets(EdgeInsets())
            .listRowBackground(Color.clear)

            if let photo {
                MeasurePhoto(image: photo, targetDiameter: plan.target) { measured in
                    measurements[round] = measured
                }.id(ObjectIdentifier(photo))
            }
        }
    }

    private var measurementPanel: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Measure the diameter").font(.headline).accessibilityAddTraits(.isHeader)
            VStack(alignment: .leading, spacing: 8) {
                if ARWorldTrackingConfiguration.isSupported {
                    Button {
                        showingARMeasurement = true
                    } label: {
                        Label("Measure in AR", systemImage: "arkit")
                            .frame(maxWidth: .infinity, minHeight: 32)
                    }
                    .tint(logoCoral)
                }
                PhotosPicker(selection: $selectedPhoto, matching: .images) {
                    Label("Choose Photo", systemImage: "photo")
                        .frame(maxWidth: .infinity, minHeight: 32)
                }
                .tint(sky)
            }
            .buttonStyle(.borderedProminent)
            .buttonBorderShape(.capsule)
            .foregroundStyle(ink)
            .disabled(completedRounds.isEmpty)

            if completedRounds.isEmpty {
                Text("Tick off your latest finished round to measure it.")
                    .foregroundStyle(.secondary)
            } else {
                Text("For photos, use an overhead view with a ruler beside the coaster.")
                    .font(.footnote).foregroundStyle(.secondary)
            }
            if let diameter {
                Text("About \(diameter, specifier: "%.1f") cm across")
                    .font(.headline).foregroundStyle(cobalt)
                Text(remainingRoundsMessage(for: diameter, after: round))
                    .font(.subheadline.weight(.semibold))
                if let forecast, liesFlat, Int(stitches) == currentRound.stitches {
                    Text("At this pace, about \(forecast, specifier: "%.1f") cm after round \(plan.rounds).")
                        .font(.footnote).foregroundStyle(.secondary)
                }
            }
            if photoError { Text("That photo couldn’t be opened. Try another image.") }
        }
    }

    var body: some View {
        Form {
            overview
            roundChecklist
            if round > 1 {
                Section("Check round \(round)") {
                    TextField("Stitches you counted", text: $stitches).keyboardType(.numberPad)
                    Toggle("Coaster lies flat", isOn: $liesFlat)
                    if currentRound.color != .cream || plan.roundEdits.values.contains(where: { $0.color != nil }) {
                        LabeledContent("Yarn color", value: currentRound.color.rawValue)
                    }
                }
            }
            Section("Magic ring video") {
                if videoLoadFailed {
                    Text("The video couldn’t load.")
                    Button("Try again") { videoLoadFailed = false }
                } else {
                    YouTubePlayer(videoID: CoasterPattern.magicRingVideoID) { videoLoadFailed = true }
                }
            }
        }
        .scrollContentBackground(.hidden)
        .safeAreaInset(edge: .top, spacing: 0) {
            HStack(spacing: 12) {
                Button(action: returnHome) {
                    Image(systemName: "chevron.backward")
                        .font(.system(size: 19, weight: .semibold))
                        .frame(width: 44, height: 44)
                        .background(.regularMaterial, in: Circle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Back to Home")

                Text("Check your progress")
                    .font(.title2.bold())
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity)
                    .accessibilityAddTraits(.isHeader)

                Color.clear
                    .frame(width: 44, height: 44)
                    .accessibilityHidden(true)
            }
            .foregroundStyle(ink)
            .padding(.horizontal, 24)
            .padding(.vertical, 8)
            .background(cream)
        }
        .background(cream)
        .toolbar(.hidden, for: .navigationBar)
        .navigationBarBackButtonHidden()
        .onAppear { setNavigationHidden(.progress, true) }
        .onDisappear { setNavigationHidden(.progress, false) }
        .onChange(of: round) {
            photo = nil
            selectedPhoto = nil
            photoError = false
            stitches = ""
            liesFlat = true
        }
        .onChange(of: completedRounds.isEmpty) { _, isEmpty in
            if isEmpty {
                photo = nil
                selectedPhoto = nil
                photoError = false
            }
        }
        .task(id: selectedPhoto) {
            guard let item = selectedPhoto else { return }
            let data = try? await item.loadTransferable(type: Data.self)
            guard !Task.isCancelled else { return }
            if let data, let image = UIImage(data: data) {
                measurements[round] = nil
                photo = image
                photoError = false
            } else {
                photoError = true
            }
        }
        .fullScreenCover(isPresented: $showingARMeasurement) {
            let measuredRound = round
            ARCoasterMeasurement(round: measuredRound, target: plan.target) { diameter in
                remainingRoundsMessage(for: diameter, after: measuredRound)
            } onSave: { diameter in
                photo = nil
                selectedPhoto = nil
                photoError = false
                measurements[measuredRound] = diameter
                arStoppingRound = additionalRoundsNeeded(for: diameter, after: measuredRound).map { measuredRound + $0 }
            }
        }
    }

    private var roundChecklist: some View {
        Section("Rounds") {
            Link("Original coaster pattern", destination: patternURL)
            ForEach(plan.crochetRounds) { round in
                let isCurrent = round.number > 1 && round.number == self.round
                let isEstimatedStop = round.number == arStoppingRound
                let isComplete = Binding(
                    get: { completedRounds.contains(round.number) },
                    set: { complete in
                        if complete {
                            completedRounds.insert(round.number)
                        } else {
                            completedRounds.remove(round.number)
                        }
                    }
                )
                let title = round.number == 1 ? Text("Round 1 · Magic ring") : Text("Round \(round.number)")
                let details = Text("\(round.stitches) stitches · \(round.color.rawValue)")

                VStack(alignment: .leading, spacing: 6) {
                    HStack(spacing: 12) {
                        Button {
                            isComplete.wrappedValue.toggle()
                        } label: {
                            HStack(spacing: 12) {
                                Image(systemName: isComplete.wrappedValue ? "checkmark.square.fill" : "square")
                                    .font(.title3)
                                    .foregroundStyle(cobalt)
                                VStack(alignment: .leading, spacing: 4) {
                                    title.font(.headline)
                                    HStack(spacing: 6) {
                                        Circle()
                                            .fill(Color(uiColor: round.color.uiColor))
                                            .overlay { Circle().strokeBorder(.secondary.opacity(0.4)) }
                                            .frame(width: 12, height: 12)
                                        details.font(.subheadline).foregroundStyle(.secondary)
                                    }
                                }
                            }
                            .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                            .contentShape(Rectangle())
                            .foregroundStyle(ink)
                        }
                        .buttonStyle(.plain)
                        .accessibilityRepresentation {
                            Toggle(isOn: isComplete) {
                                if isEstimatedStop {
                                    Text("\(title), estimated stop, \(round.stitches) stitches, \(round.color.rawValue)")
                                } else {
                                    Text("\(title), \(round.stitches) stitches, \(round.color.rawValue)")
                                }
                            }
                            .accessibilityAddTraits(isCurrent ? .isSelected : [])
                        }

                        if isEstimatedStop || isCurrent {
                            Text(isEstimatedStop ? "Estimated stop" : "Checking")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(cobalt)
                        }
                    }

                    Text(plan.instructions(for: round.number))
                        .font(.subheadline)
                        .foregroundStyle(ink)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(.vertical, 4)
                .alignmentGuide(.listRowSeparatorLeading) { $0[.leading] }
                .alignmentGuide(.listRowSeparatorTrailing) { $0[.trailing] }
                .listRowSeparator(round.number < plan.rounds || (arStoppingRound ?? 0) > plan.rounds ? .visible : .hidden,
                                  edges: .bottom)
                .listRowBackground(isEstimatedStop ? sky.opacity(0.28) : Color(uiColor: .secondarySystemGroupedBackground))
            }
            if let arStoppingRound, arStoppingRound > plan.rounds {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Estimated stop · Round \(arStoppingRound)")
                        .font(.headline)
                        .foregroundStyle(cobalt)
                    Text("Beyond the \(plan.rounds) rounds in this pattern.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                .listRowBackground(sky.opacity(0.28))
            }
        }
    }
}

private enum ARMeasurementStage: Equatable {
    case scanning, firstEdge, oppositeEdge, measured(Double)

    var diameter: Double? {
        if case let .measured(diameter) = self { return diameter }
        return nil
    }
}

private struct ARCoasterMeasurement: View {
    let round: Int
    let target: Double
    let feedback: (Double) -> String
    let onSave: (Double) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var cameraAllowed: Bool?
    @State private var stage = ARMeasurementStage.scanning

    var body: some View {
        VStack(spacing: 12) {
            HStack {
                Text("Measure round \(round) in AR")
                    .font(.headline)
                    .accessibilityAddTraits(.isHeader)
                Spacer()
                Button("Close", systemImage: "xmark") { dismiss() }
                    .labelStyle(.iconOnly)
                    .frame(minWidth: 44, minHeight: 44)
            }

            switch cameraAllowed {
            case true?:
                ARCoasterRuler(stage: $stage)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .overlay {
                        if stage == .scanning {
                            Image(systemName: "viewfinder")
                                .font(.system(size: 56, weight: .light))
                                .foregroundStyle(.white)
                                .shadow(color: .black, radius: 2)
                                .allowsHitTesting(false)
                                .accessibilityHidden(true)
                        }
                    }
                    .clipShape(.rect(cornerRadius: 16))
                if let diameter = stage.diameter {
                    Text("About \(diameter, specifier: "%.1f") cm across · \(target, specifier: "%.1f") cm target")
                        .font(.headline)
                    Text(feedback(diameter))
                    Button("Use measurement") {
                        onSave(diameter)
                        dismiss()
                    }
                    .buttonStyle(.borderedProminent)
                }
                switch stage {
                case .scanning:
                    Text("Centre the coaster on a flat, contrasting surface and hold your device above it. You can also tap an edge to measure manually.")
                    Button("Measure manually") { stage = .firstEdge }.buttonStyle(.bordered)
                case .firstEdge:
                    Text("Tap an edge of the coaster to begin.")
                    Button("Scan again") { stage = .scanning }.buttonStyle(.bordered)
                case .oppositeEdge:
                    Text("Tap the opposite edge, straight across the centre.")
                    Button("Reset taps") { stage = .firstEdge }.buttonStyle(.bordered)
                case .measured:
                    Button("Measure manually") { stage = .firstEdge }.buttonStyle(.bordered)
                }
            case false?:
                ContentUnavailableView("Camera access is off", systemImage: "camera",
                                       description: Text("Allow camera access in Settings to measure in AR."))
            case nil:
                ProgressView().frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .font(.subheadline)
        .multilineTextAlignment(.center)
        .padding(16)
        .background(cream.ignoresSafeArea())
        .task {
            let allowed = await AVCaptureDevice.requestAccess(for: .video)
            if !Task.isCancelled { cameraAllowed = allowed }
        }
    }
}

private struct ARCoasterRuler: UIViewRepresentable {
    @Binding var stage: ARMeasurementStage

    func makeCoordinator() -> Coordinator { Coordinator(stage: $stage) }

    func makeUIView(context: Context) -> ARView {
        let view = ARView(frame: .zero, cameraMode: .ar, automaticallyConfigureSession: false)
        let config = ARWorldTrackingConfiguration()
        config.planeDetection = [.horizontal]
        let tap = UITapGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.markEdge(_:)))
        view.addGestureRecognizer(tap)
        view.session.run(config)
        context.coordinator.startScanning(in: view)
        return view
    }

    func updateUIView(_ view: ARView, context: Context) {
        context.coordinator.updateStage(stage)
    }

    static func dismantleUIView(_ view: ARView, coordinator: Coordinator) {
        coordinator.stopScanning()
        view.session.pause()
    }

    @MainActor
    final class Coordinator: NSObject {
        private let stage: Binding<ARMeasurementStage>
        private var firstEdge: SIMD3<Float>?
        private var markerAnchor: AnchorEntity?
        private var scanTimer: Timer?
        private var isProcessingFrame = false
        private var lastStage: ARMeasurementStage?
        private var previousOutline: CoasterOutline?
        private var matchingScans = 0

        init(stage: Binding<ARMeasurementStage>) { self.stage = stage }

        func updateStage(_ stage: ARMeasurementStage) {
            guard stage != lastStage else { return }
            lastStage = stage
            guard stage == .firstEdge || stage == .scanning else { return }
            markerAnchor?.removeFromParent()
            markerAnchor = nil
            firstEdge = nil
            previousOutline = nil
            matchingScans = 0
        }

        func startScanning(in view: ARView) {
            scanTimer = Timer.scheduledTimer(withTimeInterval: 0.45, repeats: true) { [weak self, weak view] _ in
                Task { @MainActor in
                    if let view { self?.scanFrame(in: view) }
                }
            }
        }

        func stopScanning() {
            scanTimer?.invalidate()
            scanTimer = nil
        }

        private func scanFrame(in view: ARView) {
            guard stage.wrappedValue == .scanning, !isProcessingFrame,
                  let orientation = view.window?.windowScene?.interfaceOrientation,
                  orientation != .unknown, !view.bounds.isEmpty,
                  let frame = view.session.currentFrame, case .normal = frame.camera.trackingState,
                  abs(frame.camera.transform.columns.2.y) > 0.72,
                  let table = view.raycast(from: CGPoint(x: view.bounds.midX, y: view.bounds.midY),
                                           allowing: .existingPlaneGeometry, alignment: .horizontal).first
            else { return }

            isProcessingFrame = true
            let camera = frame.camera
            let viewport = view.bounds.size
            let imageToView = frame.displayTransform(for: orientation, viewportSize: viewport)
            let plane = table.worldTransform
            let image = frame.capturedImage

            Task { [weak self, weak view] in
                let contours = await Task.detached(priority: .userInitiated) {
                    CoasterOutline.contours(in: image)
                }.value
                guard let self else { return }
                isProcessingFrame = false
                guard let view, scanTimer != nil, stage.wrappedValue == .scanning, view.bounds.size == viewport,
                      view.window?.windowScene?.interfaceOrientation == orientation else { return }

                let visible = CGRect(origin: .zero, size: viewport)
                let centre = CGPoint(x: visible.midX, y: visible.midY)
                let maximumOffset = min(viewport.width, viewport.height) * 0.16
                let candidates = contours.compactMap { contour -> CoasterOutline? in
                    let screenPoints = contour.map { point in
                        let screen = point.applying(imageToView)
                        return CGPoint(x: screen.x * viewport.width, y: screen.y * viewport.height)
                    }
                    guard screenPoints.allSatisfy(visible.insetBy(dx: 6, dy: 6).contains) else { return nil }
                    let worldPoints = screenPoints.compactMap {
                        camera.unprojectPoint($0, ontoPlane: plane, orientation: orientation, viewportSize: viewport)
                    }
                    guard worldPoints.count == screenPoints.count, let outline = CoasterOutline(points: worldPoints) else { return nil }
                    let projected = camera.projectPoint(outline.centre, orientation: orientation, viewportSize: viewport)
                    guard hypot(projected.x - centre.x, projected.y - centre.y) <= maximumOffset else { return nil }
                    return outline
                }
                accept(candidates.max { $0.width < $1.width }, camera: camera, in: view)
            }
        }

        private func accept(_ outline: CoasterOutline?, camera: ARCamera, in view: ARView) {
            guard let outline else {
                previousOutline = nil
                matchingScans = 0
                return
            }
            if let previousOutline, outline.agrees(with: previousOutline) {
                matchingScans += 1
            } else {
                matchingScans = 1
            }
            previousOutline = outline
            guard matchingScans >= 3 else { return }

            let right = camera.transform.columns.0
            let offset = simd_normalize(SIMD3(right.x, 0, right.z)) * (outline.width / 2)
            let first = outline.centre - offset
            placeFirstEdge(first, in: view)
            finishMeasurement(offset: offset * 2)
        }

        @objc func markEdge(_ tap: UITapGestureRecognizer) {
            guard stage.wrappedValue.diameter == nil, let view = tap.view as? ARView,
                  case .normal? = view.session.currentFrame?.camera.trackingState else { return }
            let location = tap.location(in: view)
            let hit = view.raycast(from: location, allowing: .existingPlaneGeometry, alignment: .horizontal).first
                ?? view.raycast(from: location, allowing: .estimatedPlane, alignment: .horizontal).first
            guard let hit else { return }
            let translation = hit.worldTransform.columns.3
            let point = SIMD3(translation.x, translation.y, translation.z)

            if let firstEdge {
                finishMeasurement(offset: point - firstEdge)
            } else {
                placeFirstEdge(point, in: view)
                stage.wrappedValue = .oppositeEdge
            }
        }

        private func placeFirstEdge(_ point: SIMD3<Float>, in view: ARView) {
            let anchor = AnchorEntity(world: point)
            addMarker(at: [0, 0.005, 0], to: anchor)
            view.scene.addAnchor(anchor)
            firstEdge = point
            markerAnchor = anchor
        }

        private func finishMeasurement(offset: SIMD3<Float>) {
            let width = hypot(offset.x, offset.z)
            guard let markerAnchor, abs(offset.y) <= 0.025, width >= 0.005 else { return }
            addMarker(at: [offset.x, 0.005, offset.z], to: markerAnchor)
            let line = ModelEntity(mesh: .generateBox(size: [width, 0.002, 0.002]),
                                   materials: [UnlitMaterial(color: UIColor(cobalt))])
            line.position = [offset.x / 2, 0.005, offset.z / 2]
            line.orientation = simd_quatf(angle: atan2(-offset.z, offset.x), axis: [0, 1, 0])
            markerAnchor.addChild(line)
            stage.wrappedValue = .measured(Double(width) * 100)
        }

        private func addMarker(at point: SIMD3<Float>, to anchor: AnchorEntity) {
            let marker = ModelEntity(mesh: .generateSphere(radius: 0.004),
                                     materials: [UnlitMaterial(color: UIColor(cobalt))])
            marker.position = point
            anchor.addChild(marker)
        }
    }
}

private struct CoasterOutline {
    let centre: SIMD3<Float>
    let width: Float

    init?(points: [SIMD3<Float>]) {
        guard let first = points.first else { return nil }
        let bounds = points.reduce(into: (min: first, max: first)) { bounds, point in
            bounds.min = simd_min(bounds.min, point)
            bounds.max = simd_max(bounds.max, point)
        }
        let span = bounds.max - bounds.min
        let largest = max(span.x, span.z)
        guard (0.008...0.4).contains(largest), min(span.x, span.z) >= largest * 0.78 else { return nil }

        let centre = (bounds.min + bounds.max) / 2
        let radius = (span.x + span.z) / 4
        let offsets = points.map { $0 - centre }
        let deviation = offsets.reduce(0) { $0 + abs(hypot($1.x, $1.z) - radius) } / Float(offsets.count)
        let sectors = Set(offsets.map { Int((atan2($0.z, $0.x) + .pi) / (.pi / 4)) % 8 })
        guard deviation <= radius * 0.10, sectors.count == 8 else { return nil }
        self.centre = centre
        width = radius * 2
    }

    func agrees(with other: CoasterOutline) -> Bool {
        abs(width - other.width) <= max(0.002, width * 0.08) && simd_distance(centre, other.centre) <= 0.015
    }

    static func contours(in image: CVPixelBuffer) -> [[CGPoint]] {
        [true, false].flatMap { darkOnLight -> [[CGPoint]] in
            let request = VNDetectContoursRequest()
            request.maximumImageDimension = 512
            request.detectsDarkOnLight = darkOnLight
            let handler = VNImageRequestHandler(cvPixelBuffer: image, orientation: .up)
            guard (try? handler.perform([request])) != nil, let result = request.results?.first else { return [] }
            return result.topLevelContours.flatMap { [$0] + $0.childContours }.compactMap { contour in
                let bounds = contour.normalizedPath.boundingBox
                guard bounds.width >= 0.035, bounds.height >= 0.035, contour.pointCount >= 16 else { return nil }
                let points = contour.normalizedPoints
                let count = min(points.count, 48)
                return (0..<count).map { index in
                    let point = points[index * points.count / count]
                    // Vision uses a lower-left origin. ARKit's display transform expects upper-left.
                    return CGPoint(x: CGFloat(point.x), y: 1 - CGFloat(point.y))
                }
            }
        }
    }
}

private struct YouTubePlayer: UIViewRepresentable {
    let videoID: String
    let onLoadFailure: () -> Void

    func makeCoordinator() -> Coordinator { Coordinator(onLoadFailure: onLoadFailure) }

    func makeUIView(context: Context) -> WKWebView {
        let configuration = WKWebViewConfiguration()
        configuration.allowsInlineMediaPlayback = true
        let webView = WKWebView(frame: .zero, configuration: configuration)
        webView.navigationDelegate = context.coordinator
        webView.scrollView.isScrollEnabled = false

        var request = URLRequest(url: URL(string: "https://www.youtube.com/embed/\(videoID)?playsinline=1")!)
        if let bundleID = Bundle.main.bundleIdentifier {
            request.setValue("https://\(bundleID.lowercased())", forHTTPHeaderField: "Referer")
        }
        webView.load(request)
        return webView
    }

    func updateUIView(_ webView: WKWebView, context: Context) {}

    func sizeThatFits(_ proposal: ProposedViewSize, uiView: WKWebView, context: Context) -> CGSize? {
        guard let width = proposal.width, width.isFinite else { return nil }
        return CGSize(width: width, height: max(200, width * 9 / 16))
    }

    final class Coordinator: NSObject, WKNavigationDelegate {
        let onLoadFailure: () -> Void

        init(onLoadFailure: @escaping () -> Void) {
            self.onLoadFailure = onLoadFailure
        }

        func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
            if (error as? URLError)?.code != .cancelled { onLoadFailure() }
        }

        func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
            if (error as? URLError)?.code != .cancelled { onLoadFailure() }
        }
    }
}

struct MeasurePhoto: View {
    let image: UIImage
    let targetDiameter: Double
    let onMeasure: (Double?) -> Void
    @State private var points: [CGPoint] = []
    private var instructions: [String] {
        [
            "Tap a centimetre mark on the ruler.",
            "Tap a second mark exactly 5 cm away.",
            "Tap one coaster edge. Measure parallel to the ruler.",
            "Tap the opposite edge across the centre.",
            "Dashed ring shows your \(targetDiameter.formatted(.number.precision(.fractionLength(1)))) cm target."
        ]
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(instructions[points.count]).font(.callout)
            Image(uiImage: image)
                .resizable()
                .aspectRatio(contentMode: .fit)
                .frame(maxWidth: 500)
                .overlay {
                    GeometryReader { geometry in
                        Canvas { context, size in
                            let displayPoints = points.map {
                                CGPoint(x: $0.x * size.width, y: $0.y * size.height)
                            }
                            if displayPoints.count == 4 {
                                let scale = distance(displayPoints[0], displayPoints[1]) / 5
                                let center = CGPoint(x: (displayPoints[2].x + displayPoints[3].x) / 2,
                                                     y: (displayPoints[2].y + displayPoints[3].y) / 2)
                                let width = targetDiameter * scale
                                let ring = CGRect(x: center.x - width / 2, y: center.y - width / 2,
                                                  width: width, height: width)
                                context.stroke(Path(ellipseIn: ring), with: .color(.white),
                                               style: StrokeStyle(lineWidth: 3, dash: [7, 5]))
                            }
                            for point in displayPoints {
                                context.fill(Path(ellipseIn: CGRect(x: point.x - 5, y: point.y - 5,
                                                                   width: 10, height: 10)), with: .color(coral))
                            }
                        }
                        .contentShape(Rectangle())
                        .gesture(SpatialTapGesture().onEnded { tap in
                            guard points.count < 4 else { return }
                            let size = geometry.size
                            let point = CGPoint(x: tap.location.x / size.width, y: tap.location.y / size.height)
                            if points.count == 1 || points.count == 3 {
                                let previous = points[points.count - 1]
                                let delta = hypot((point.x - previous.x) * size.width,
                                                  (point.y - previous.y) * size.height)
                                guard delta >= 8 else { return }
                            }
                            points.append(point)
                            if points.count == 4 {
                                let displayed = points.map { CGPoint(x: $0.x * size.width, y: $0.y * size.height) }
                                onMeasure(5 * distance(displayed[2], displayed[3]) / distance(displayed[0], displayed[1]))
                            }
                        })
                    }
                }
                .clipped()
            Button("Reset taps") {
                points = []
                onMeasure(nil)
            }.disabled(points.isEmpty)
        }
    }

    private func distance(_ a: CGPoint, _ b: CGPoint) -> Double {
        hypot(a.x - b.x, a.y - b.y)
    }
}

@MainActor
func patternEntity(_ surfaces: [CrochetProgram.Surface], finish: PreviewYarnFinish) throws -> Entity {
    let materials = YarnMaterials()
    let root = Entity()
    for surface in surfaces {
        let rgb = surface.color
        let color = UIColor(red: CGFloat((rgb >> 16) & 255)/255, green: CGFloat((rgb >> 8) & 255)/255,
                            blue: CGFloat(rgb & 255)/255, alpha: 1)
        let mesh = try CoasterAR.Coordinator.roundMesh(surface.name, strand: surface.strand)
        let child = ModelEntity(mesh: mesh, materials: [materials.material(color, finish: finish)])
        child.name = surface.name
        root.addChild(child)
    }
    return root
}

@MainActor
private final class YarnMaterials {
    private lazy var plyTexture = Self.makeYarnTexture(normalMap: true)
    private lazy var fleckTexture = Self.makeYarnTexture(normalMap: false)
    func material(_ color: UIColor, finish: PreviewYarnFinish) -> PhysicallyBasedMaterial {
        var material = PhysicallyBasedMaterial()
        material.baseColor = .init(tint: color)
        material.roughness = .init(floatLiteral: finish.roughness)
        if let plyTexture {
            material.normal = .init(texture: .init(plyTexture))
        }
        if finish == .tweed, let fleckTexture {
            material.baseColor = .init(tint: color, texture: .init(fleckTexture))
        }
        return material
    }

    private static func makeYarnTexture(normalMap: Bool) -> TextureResource? {
        let size = 128
        var pixels = [UInt8]()
        pixels.reserveCapacity(size * size * 4)
        for y in 0..<size {
            for x in 0..<size {
                if normalMap {
                    // Integer frequencies make the ply pattern meet across both UV seams.
                    let phase = 2 * Float.pi * Float(3 * x + 3 * y) / Float(size)
                    let slope = sin(phase) * 0.16
                    let normal = simd_normalize(SIMD3<Float>(slope, slope * 0.375, 1))
                    for component in [normal.x, normal.y, normal.z] {
                        pixels.append(UInt8((component * 0.5 + 0.5) * 255))
                    }
                } else {
                    let cell = (x / 5 + 37 * (y / 3)) &* 1_103_515_245 &+ 12_345
                    let fleck = (cell >> 16) & 31
                    let tone: UInt8 = fleck < 3 ? 206 : 255
                    pixels.append(contentsOf: [tone, tone, tone])
                }
                pixels.append(255)
            }
        }
        guard let provider = CGDataProvider(data: Data(pixels) as CFData),
              let image = CGImage(width: size, height: size, bitsPerComponent: 8,
                                  bitsPerPixel: 32, bytesPerRow: size * 4,
                                  space: CGColorSpaceCreateDeviceRGB(),
                                  bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.last.rawValue),
                                  provider: provider, decode: nil, shouldInterpolate: true,
                                  intent: .defaultIntent) else { return nil }
        return try? TextureResource(image: image, options: .init(semantic: normalMap ? .normal : .color))
    }

}
