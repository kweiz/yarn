import ARKit
import PhotosUI
import RealityKit
import SwiftUI
import UIKit

private let cobalt = Color("BrandBlue")
private let cream = Color("Sand")
private let ink = Color(red: 0.12549, green: 0.12549, blue: 0.12549)
private let sky = Color("SkyBlue")
private let coral = Color(red: 0.84, green: 0.29, blue: 0.21)
private let logoCoral = Color(red: 254.0 / 255, green: 123.0 / 255, blue: 92.0 / 255)
private let pageContentWidth: CGFloat = 600
private let patternURL = URL(string: "https://stitchnpattern.com/patterns/round-coasters.html#half-double-crochet-version")!

@main
struct YarnApp: App {
    var body: some SwiftUI.Scene {
        WindowGroup {
            AppRootView()
                .tint(cobalt)
                .preferredColorScheme(.light)
        }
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

private struct YarnNavigationVisibilityKey: EnvironmentKey {
    static let defaultValue: (Bool) -> Void = { _ in }
}

private extension EnvironmentValues {
    var isYarnTabActive: Bool {
        get { self[YarnTabActiveKey.self] }
        set { self[YarnTabActiveKey.self] = newValue }
    }

    var setYarnNavigationHidden: (Bool) -> Void {
        get { self[YarnNavigationVisibilityKey.self] }
        set { self[YarnNavigationVisibilityKey.self] = newValue }
    }
}

private enum YarnTab: String, CaseIterable {
    case home = "Home"
    case camera = "Camera"
    case profile = "Me"

    func symbol(selected: Bool) -> String {
        switch self {
        case .home: selected ? "house.fill" : "house"
        case .camera: "camera.fill"
        case .profile: selected ? "person.crop.circle.fill" : "person.crop.circle"
        }
    }
}

private struct YarnNavigation: View {
    @Environment(\.verticalSizeClass) private var verticalSizeClass
    @State private var selectedTab: YarnTab = .home
    @State private var tabBeforeCamera: YarnTab = .home
    @State private var hidesNavigation = false

    var body: some View {
        GeometryReader { window in
            let showsRail = window.size.width >= 740 && verticalSizeClass != .compact
            ZStack {
                page(.home) { PatternView() }
                page(.camera) {
                    PreviewView(startsInAR: true) { selectTab(tabBeforeCamera) }
                }
                page(.profile) { ProfileView() }
            }
            .safeAreaInset(edge: .leading, spacing: 0) {
                if showsRail && !hidesNavigation { rail }
            }
            .safeAreaInset(edge: .bottom, spacing: 0) {
                if !showsRail && !hidesNavigation { bottomBar }
            }
        }
        .background(cream)
    }

    private func page<Content: View>(_ tab: YarnTab, @ViewBuilder content: () -> Content) -> some View {
        let isActive = selectedTab == tab
        return NavigationStack { content() }
            .environment(\.isYarnTabActive, isActive)
            .environment(\.setYarnNavigationHidden, { hidden in
                if selectedTab == tab { hidesNavigation = hidden }
            })
            .opacity(isActive ? 1 : 0)
            .allowsHitTesting(isActive)
            .accessibilityHidden(!isActive)
    }

    private func selectTab(_ tab: YarnTab) {
        guard selectedTab != tab else { return }
        if tab == .camera { tabBeforeCamera = selectedTab }
        hidesNavigation = false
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
                    .font(.system(.largeTitle, design: .serif, weight: .heavy))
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
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                Image("YarnWordmark")
                    .resizable()
                    .scaledToFit()
                    .frame(maxWidth: 280)
                    .padding(.horizontal, 32)
                    .padding(.vertical, 30)
                    .frame(maxWidth: .infinity)
                    .accessibilityLabel("yARn")
                Text("Pick Your First Project")
                    .font(.system(.largeTitle, design: .serif, weight: .heavy))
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

    private var horizontalInset: CGFloat {
        UIDevice.current.userInterfaceIdiom == .phone || horizontalSizeClass == .compact ? 24 : 32
    }

    var body: some View {
        ZStack(alignment: .top) {
            ScrollView {
                VStack(spacing: 0) {
                    Image("CoasterProjectPhoto")
                        .resizable()
                        .scaledToFit()
                        .frame(maxWidth: .infinity)
                        .accessibilityLabel("Four round crochet coasters in cream, sage, and blue")
                        .overlay(alignment: .bottomLeading) {
                            if ARWorldTrackingConfiguration.isSupported {
                                NavigationLink {
                                    PreviewView(startsInAR: true)
                                } label: {
                                    Label("Preview on Table in AR", systemImage: "arkit")
                                        .foregroundStyle(ink)
                                }
                                .buttonStyle(.borderedProminent)
                                .buttonBorderShape(.capsule)
                                .controlSize(.large)
                                .tint(logoCoral)
                                .padding(.horizontal, horizontalInset)
                                .padding(.bottom, 16)
                            }
                        }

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
            NavigationLink {
                PreviewView()
            } label: {
                Label("Start Project", systemImage: "arrow.right")
                    .font(.headline)
                    .frame(maxWidth: .infinity, minHeight: 44)
            }
            .buttonStyle(.borderedProminent)
            .buttonBorderShape(.capsule)
            .controlSize(.large)
            .tint(sky)
            .foregroundStyle(ink)
            .padding(.horizontal, horizontalInset)
            .padding(.vertical, 10)
            .frame(maxWidth: .infinity)
            .background(.regularMaterial)
        }
        .background(cream.ignoresSafeArea())
        .foregroundStyle(ink)
        .toolbar(.hidden, for: .navigationBar)
        .onAppear { setNavigationHidden(true) }
        .onDisappear { setNavigationHidden(false) }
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
                fact("Key stitch", value: "Half double crochet")
                fact("Difficulty", value: "Beginner")
            }

            VStack(alignment: .leading, spacing: 12) {
                Text("What you’ll learn")
                    .font(.headline)
                    .accessibilityAddTraits(.isHeader)
                skill("Start with a magic circle")
                skill("Work half double crochet in joined rounds")
                skill("Space increases to keep your coaster flat")
            }
            .padding(18)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(sky.opacity(0.15), in: .rect(cornerRadius: 20))

            VStack(alignment: .leading, spacing: 12) {
                Text("Preparation")
                    .font(.title2.bold())
                    .accessibilityAddTraits(.isHeader)
                GroupBox {
                    VStack(alignment: .leading, spacing: 12) {
                        Label("Aran cotton and a 4 mm hook", systemImage: "circle.grid.2x2")
                        Label("Stitch marker and a metric ruler", systemImage: "ruler")
                        Link(destination: patternURL) {
                            Label("Read the six-round pattern", systemImage: "arrow.up.right")
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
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
    static let originalRounds = 6
    static let diameterRange = 4.0...30.0
    static let roundRange = 2...18
    static let magicCircleURL = URL(string: "https://stitchnpattern.com/crochet-stitches/magic-ring.html")!

    static func stitches(in round: Int) -> Int { round * 8 }

    static func target(from diameter: Double) -> Double {
        min(diameterRange.upperBound, max(diameterRange.lowerBound, (diameter * 10).rounded() / 10))
    }

    static func instructions(for round: Int) -> String {
        switch round {
        case 0:
            return "Make an adjustable yarn loop. Work the first stitches into the loop, then pull the tail to close the centre."
        case 1:
            return "Chain 2, work eight half double crochet stitches into the loop, and pull it closed. Slip stitch into the first half double crochet."
        case 2:
            return "Chain 2. Work two half double crochet stitches into each stitch around. Slip stitch into the first half double crochet."
        default:
            let between = round - 2
            let group = "\(plainStitches(between)), then increase"
            if round.isMultiple(of: 2) {
                let first = between / 2
                return "Chain 2. Work \(plainStitches(first)), then increase. Repeat [\(group)] seven times, then work \(plainStitches(between - first)). Join with a slip stitch."
            }
            return "Chain 2. Repeat [\(group)] eight times. Join with a slip stitch."
        }
    }

    private static func plainStitches(_ count: Int) -> String {
        "\(count) plain \(count == 1 ? "stitch" : "stitches")"
    }
}

private enum CoasterYarn: String, CaseIterable {
    case aran = "Aran cotton"
    case bulky = "Bulky cotton"
}

private struct CoasterSetup: Equatable {
    var yarn: CoasterYarn
    var hook: Int

    static let original = CoasterSetup(yarn: .aran, hook: 4)
    static let hooks = [4, 5, 6, 7]
    static let suggested = [original, CoasterSetup(yarn: .aran, hook: 5), CoasterSetup(yarn: .bulky, hook: 7)]

    // Prototype estimates based on the original 10 cm pattern with illustrative material offsets.
    var diameterPerRound: Double {
        (CoasterPattern.originalDiameter + (yarn == .bulky ? 1.5 : 0) + Double(hook - 4) * 0.8)
            / Double(CoasterPattern.originalRounds)
    }
}

private struct CoasterPlan {
    let setup: CoasterSetup
    let rounds: Int
    let target: Double

    var estimatedDiameter: Double { diameter(after: rounds) }

    func diameter(after round: Int) -> Double { setup.diameterPerRound * Double(round) }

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
    @Environment(\.isYarnTabActive) private var isTabActive
    @Environment(\.setYarnNavigationHidden) private var setNavigationHidden
    @State private var setup = CoasterSetup.original
    @State private var requestedDiameter: Double?
    @State private var recommendSetup = true
    @State private var round = 0
    @State private var useAR: Bool
    @State private var placed = false
    @State private var isRouteVisible = false
    private let onCameraClose: (() -> Void)?

    init(startsInAR: Bool = false, onCameraClose: (() -> Void)? = nil) {
        _useAR = State(initialValue: startsInAR && ARWorldTrackingConfiguration.isSupported)
        self.onCameraClose = onCameraClose
    }

    private var isCameraOpen: Bool { useAR && isTabActive && isRouteVisible }

    private var plan: CoasterPlan {
        guard let requestedDiameter else { return .original(using: setup) }
        return .fit(target: requestedDiameter, preferred: setup, recommend: recommendSetup)
    }

    private var previewDiameter: Double { requestedDiameter ?? plan.estimatedDiameter }

    private func setTarget(_ diameter: Double) {
        requestedDiameter = CoasterPattern.target(from: diameter)
        recommendSetup = true
    }

    private func updateSetup(_ updated: CoasterSetup) {
        setup = updated
        recommendSetup = false
    }

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(alignment: .top, spacing: 24) {
                preview.frame(minWidth: 390, minHeight: 440)
                ScrollView { controls }.frame(width: 290)
            }
            ScrollView {
                VStack(spacing: 20) {
                    preview.frame(minHeight: 420)
                    controls
                }
            }
        }
        .padding(24)
        .background(cream)
        .navigationTitle("Coaster preview")
        .toolbar(useAR ? .hidden : .visible, for: .navigationBar)
        .onChange(of: isCameraOpen, initial: true) { _, open in
            setNavigationHidden(open)
        }
        .onChange(of: plan.rounds) { _, limit in
            round = min(round, limit)
        }
        .onChange(of: isTabActive) { _, active in
            if !active { placed = false }
        }
        .onAppear { isRouteVisible = true }
        .onDisappear {
            isRouteVisible = false
            placed = false
        }
    }

    @ViewBuilder
    private var preview: some View {
        if isCameraOpen {
            CoasterAR(diameter: previewDiameter, placed: $placed, onResize: setTarget)
                .frame(maxWidth: .infinity, minHeight: 420, maxHeight: .infinity)
                .overlay(alignment: .top) {
                    HStack(spacing: 8) {
                        Label("\(previewDiameter, specifier: "%.1f") cm across", systemImage: "ruler")
                            .font(.headline).monospacedDigit()
                            .padding(.horizontal, 16).padding(.vertical, 10)
                            .background(.regularMaterial, in: Capsule())
                            .frame(maxWidth: .infinity)
                            .allowsHitTesting(false)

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
                    .padding(12)
                }
                .overlay(alignment: .bottom) {
                    Text(placed ? "Pinch the coaster to resize · White dots mark 10 cm" : "Move slowly, then tap a flat table")
                        .font(.callout.weight(.semibold))
                        .multilineTextAlignment(.center)
                        .padding(12).background(.regularMaterial, in: Capsule()).padding()
                        .allowsHitTesting(false)
                }
                .clipShape(.rect(cornerRadius: 24))
        } else {
            RoundGuide(round: $round, plan: plan)
        }
    }

    private func closeCamera() {
        placed = false
        if let onCameraClose {
            onCameraClose()
        } else {
            useAR = false
        }
    }

    private var controls: some View {
        VStack(alignment: .leading, spacing: 18) {
            Text("Round coaster").font(.system(.largeTitle, design: .serif, weight: .heavy))
                .foregroundStyle(ink)
            VStack(alignment: .leading, spacing: 8) {
                Stepper(value: Binding(get: { previewDiameter }, set: setTarget),
                        in: CoasterPattern.diameterRange, step: 0.5) {
                    Text("\(requestedDiameter == nil ? "Preview size" : "Target size") \(previewDiameter, specifier: "%.1f") cm")
                        .monospacedDigit()
                }
                Text("About \(plan.estimatedDiameter, specifier: "%.1f") cm in \(plan.rounds) rounds")
                    .font(.headline).monospacedDigit()
            }
            VStack(alignment: .leading, spacing: 10) {
                if requestedDiameter != nil && recommendSetup {
                    Text("Suggested yarn and hook").font(.subheadline.weight(.semibold))
                }
                Picker("Yarn", selection: Binding(get: { plan.setup.yarn }, set: { yarn in
                    updateSetup(CoasterSetup(yarn: yarn, hook: plan.setup.hook))
                })) {
                    ForEach(CoasterYarn.allCases, id: \.self) { Text($0.rawValue).tag($0) }
                }
                Picker("Hook", selection: Binding(get: { plan.setup.hook }, set: { hook in
                    updateSetup(CoasterSetup(yarn: plan.setup.yarn, hook: hook))
                })) {
                    ForEach(CoasterSetup.hooks, id: \.self) { Text("\($0) mm").tag($0) }
                }
            }
            Text("Finished size depends on your tension. Check your work with a ruler as you go.")
                .font(.footnote).foregroundStyle(.secondary)
            NavigationLink {
                ProgressCheck(plan: plan)
            } label: {
                Label("Start crocheting", systemImage: "arrow.right")
            }.buttonStyle(.borderedProminent).controlSize(.large)
        }
        .padding(.bottom, 4)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

private struct RoundGuide: View {
    @Binding var round: Int
    let plan: CoasterPlan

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
                    Text("\(CoasterPattern.stitches(in: round)) stitches").font(.subheadline.weight(.semibold))
                }
            }
            Text(CoasterPattern.instructions(for: round)).font(.subheadline)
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
            context.fill(circle(radius: radius), with: .color(coral.opacity(0.18)))
            for row in 1...round {
                let ringRadius = radius * Double(row) / Double(round)
                let color = row == round ? coral : coral.opacity(0.52)
                context.stroke(circle(radius: ringRadius), with: .color(color),
                               style: StrokeStyle(lineWidth: row == round ? 3 : 1.5))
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

struct CoasterAR: UIViewRepresentable {
    let diameter: Double
    @Binding var placed: Bool
    let onResize: (Double) -> Void

    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeUIView(context: Context) -> ARView {
        let view = ARView(frame: .zero, cameraMode: .ar, automaticallyConfigureSession: false)
        let config = ARWorldTrackingConfiguration()
        config.planeDetection = [.horizontal]
        view.session.run(config)
        context.coordinator.view = view
        let tap = UITapGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.place(_:)))
        let pinch = UIPinchGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.pinch(_:)))
        tap.require(toFail: pinch)
        view.addGestureRecognizer(tap)
        view.addGestureRecognizer(pinch)
        return view
    }

    func updateUIView(_ view: ARView, context: Context) {
        context.coordinator.diameter = diameter
        let placement = $placed
        context.coordinator.didPlace = { placement.wrappedValue = true }
        context.coordinator.didResize = onResize
        context.coordinator.resize()
    }

    static func dismantleUIView(_ view: ARView, coordinator: Coordinator) {
        view.session.pause()
    }

    final class Coordinator: NSObject {
        weak var view: ARView?
        var diameter = CoasterPattern.originalDiameter
        var didPlace: (() -> Void)?
        var didResize: ((Double) -> Void)?
        private var anchor: AnchorEntity?
        private var sizedPreview: Entity?
        private var pinchStartDiameter: Double?
        private lazy var coasterMaterial: UnlitMaterial? = {
            guard let image = UIImage(named: "CoasterTexture")?.cgImage,
                  let texture = try? TextureResource(image: image, options: .init(semantic: .color))
            else { return nil }
            var material = UnlitMaterial(texture: texture)
            material.blending = .transparent(opacity: .init(floatLiteral: 1))
            material.opacityThreshold = 0.15
            return material
        }()

        @objc func place(_ tap: UITapGestureRecognizer) {
            guard let view,
                  let hit = view.raycast(from: tap.location(in: view), allowing: .estimatedPlane, alignment: .horizontal).first
            else { return }
            anchor?.removeFromParent()
            let world = hit.worldTransform.columns.3
            let newAnchor = AnchorEntity(world: SIMD3(world.x, world.y, world.z))
            let camera = view.cameraTransform.translation
            let angle = atan2(camera.x - world.x, camera.z - world.z)
            let preview = Entity()
            preview.orientation = simd_quatf(angle: angle, axis: [0, 1, 0])
            let radius = Float(CoasterPattern.originalDiameter / 200)
            let edgeColor = UIColor(red: 0.81, green: 0.69, blue: 0.54, alpha: 1)
            let coaster = ModelEntity(
                mesh: .generateCylinder(height: 0.003, radius: coasterMaterial == nil ? radius : radius * 0.94),
                materials: [SimpleMaterial(color: edgeColor, isMetallic: false)]
            )
            coaster.position.y = 0.0025
            preview.addChild(coaster)
            if let coasterMaterial {
                let top = ModelEntity(mesh: .generatePlane(width: radius * 2, depth: radius * 2),
                                      materials: [coasterMaterial])
                top.position.y = 0.0042
                preview.addChild(top)
            }
            addDiameterRuler(to: preview, radius: radius)
            newAnchor.addChild(preview)
            for index in 0..<36 {
                let angle = Float(index) * 2 * .pi / 36
                let dot = ModelEntity(mesh: .generateSphere(radius: 0.001), materials: [UnlitMaterial(color: .white)])
                dot.position = [cos(angle) * radius, 0.0055, sin(angle) * radius]
                newAnchor.addChild(dot)
            }
            view.scene.addAnchor(newAnchor)
            anchor = newAnchor
            sizedPreview = preview
            resize()
            didPlace?()
        }

        func resize() {
            let factor = Float(diameter / CoasterPattern.originalDiameter)
            sizedPreview?.scale = [factor, 1, factor]
        }

        @objc func pinch(_ gesture: UIPinchGestureRecognizer) {
            switch gesture.state {
            case .began:
                guard let view, let preview = sizedPreview,
                      let ray = view.ray(through: gesture.location(in: view)),
                      abs(ray.direction.y) > 0.001 else { return }
                let centre = preview.position(relativeTo: nil)
                let distance = (centre.y + 0.0042 - ray.origin.y) / ray.direction.y
                guard distance > 0 else { return }
                let offset = ray.origin + ray.direction * distance - centre
                guard hypot(offset.x, offset.z) <= Float(diameter / 200) + 0.015 else { return }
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

        private func addDiameterRuler(to preview: Entity, radius: Float) {
            let blue = UIColor(named: "BrandBlue") ?? .systemBlue
            let material = UnlitMaterial(color: blue)
            let z = radius + 0.011
            let line = ModelEntity(mesh: .generateBox(width: radius * 2, height: 0.001, depth: 0.0017),
                                   materials: [material])
            line.position = [0, 0.003, z]
            preview.addChild(line)
            for x in [-radius, radius] {
                let tick = ModelEntity(mesh: .generateBox(width: 0.0017, height: 0.001, depth: 0.008),
                                       materials: [material])
                tick.position = [x, 0.003, z]
                preview.addChild(tick)
            }
        }
    }
}

private struct ProgressCheck: View {
    let plan: CoasterPlan
    @State private var round = 1
    @State private var stitches = ""
    @State private var liesFlat = true
    @State private var measurements: [Int: Double] = [:]
    @State private var photo: UIImage?
    @State private var selectedPhoto: PhotosPickerItem?
    @State private var showingCamera = false
    @State private var photoError = false

    private var diameter: Double? { measurements[round] }
    private var forecast: Double? {
        guard let baseline = measurements[2], let current = diameter,
              round > 2, round < plan.rounds, current > baseline else { return nil }
        return current + (current - baseline) / Double(round - 2) * Double(plan.rounds - round)
    }

    private var advice: String {
        guard let count = Int(stitches) else { return "Count from your stitch marker to get your next step." }
        if count != CoasterPattern.stitches(in: round) {
            return "Recount from the stitch marker. Round \(round) should have \(CoasterPattern.stitches(in: round)) stitches. Check the increases before continuing."
        }
        if !liesFlat { return "Check the increases and lay the coaster flat before measuring." }
        if round == 1 { return "Mark the first stitch and work round 2. Measure after that round." }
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

    var body: some View {
        Form {
            Section("Round check") {
                Picker("Finished round", selection: $round) {
                    ForEach(1...plan.rounds, id: \.self) { Text("Round \($0)").tag($0) }
                }
                TextField("Stitches you counted", text: $stitches).keyboardType(.numberPad)
                Toggle("Coaster lies flat", isOn: $liesFlat)
                Text(CoasterPattern.instructions(for: round))
                Link("Original coaster pattern", destination: patternURL)
            }
            if round > 1 {
                Section("Measure the diameter") {
                    Text("Photograph the coaster flat beside a ruler, with the camera directly overhead.")
                    if UIImagePickerController.isSourceTypeAvailable(.camera) {
                        Button("Take photo", systemImage: "camera") { showingCamera = true }
                    }
                    PhotosPicker(selection: $selectedPhoto, matching: .images) {
                        Label("Choose photo", systemImage: "photo")
                    }
                    if let photo {
                        MeasurePhoto(image: photo, targetDiameter: plan.target) { measured in
                            measurements[round] = measured
                        }.id(ObjectIdentifier(photo))
                    }
                    if let diameter {
                        Text("About \(diameter, specifier: "%.1f") cm across · \(plan.target, specifier: "%.1f") cm target")
                            .font(.headline).foregroundStyle(cobalt)
                        if let forecast, liesFlat, Int(stitches) == CoasterPattern.stitches(in: round) {
                            Text("At this pace, about \(forecast, specifier: "%.1f") cm after round \(plan.rounds).")
                        }
                    }
                    if photoError { Text("That photo couldn’t be opened. Try another image.") }
                }
            }
            Section("What to do next") {
                Text(advice).font(.headline)
                Text("\(plan.setup.yarn.rawValue) · \(plan.setup.hook) mm hook · \(plan.rounds) rounds")
                    .foregroundStyle(.secondary)
                Text("Target \(plan.target, specifier: "%.1f") cm · Starting estimate \(plan.estimatedDiameter, specifier: "%.1f") cm")
                    .foregroundStyle(.secondary)
            }
        }
        .scrollContentBackground(.hidden)
        .background(cream)
        .navigationTitle("Check your progress")
        .toolbar(.visible, for: .navigationBar)
        .onChange(of: round) {
            photo = nil
            selectedPhoto = nil
            photoError = false
            stitches = ""
            liesFlat = true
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
        .fullScreenCover(isPresented: $showingCamera) {
            CameraPhoto { image in
                if let image {
                    measurements[round] = nil
                    photo = image
                    photoError = false
                }
                showingCamera = false
            }.ignoresSafeArea()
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

struct CameraPhoto: UIViewControllerRepresentable {
    let finish: (UIImage?) -> Void

    func makeCoordinator() -> Coordinator { Coordinator(finish: finish) }

    func makeUIViewController(context: Context) -> UIImagePickerController {
        let controller = UIImagePickerController()
        controller.sourceType = .camera
        controller.delegate = context.coordinator
        return controller
    }

    func updateUIViewController(_ controller: UIImagePickerController, context: Context) {}

    final class Coordinator: NSObject, UIImagePickerControllerDelegate, UINavigationControllerDelegate {
        let finish: (UIImage?) -> Void

        init(finish: @escaping (UIImage?) -> Void) { self.finish = finish }

        func imagePickerControllerDidCancel(_ picker: UIImagePickerController) { finish(nil) }

        func imagePickerController(_ picker: UIImagePickerController,
                                   didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]) {
            finish(info[.originalImage] as? UIImage)
        }
    }
}
