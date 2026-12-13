import SwiftUI

/// Named colors for the notebook. Use system primary/secondary for text and
/// keep the native selection, focus ring and destructive action treatments.
struct JournalStyle {
    let scheme: ColorScheme

    init(_ scheme: ColorScheme) { self.scheme = scheme }

    var paper: Color {
        scheme == .dark
            ? Color(red: 0.095, green: 0.105, blue: 0.10)
            : Color(red: 0.984, green: 0.977, blue: 0.953)
    }

    var ink: Color {
        scheme == .dark
            ? Color(red: 0.58, green: 0.84, blue: 0.74)
            : Color(red: 0.09, green: 0.33, blue: 0.29)
    }

    var wash: Color { ink.opacity(scheme == .dark ? 0.13 : 0.07) }
    var rule: Color { Color.primary.opacity(0.13) }
}

struct WriteButton: View {
    let action: () -> Void
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        Button(action: action) {
            Label("New memory", systemImage: "square.and.pencil")
                .font(.headline)
                .foregroundStyle(scheme == .dark ? Color.black : Color.white)
                .padding(.horizontal, 22)
                .padding(.vertical, 10)
                .frame(minHeight: 46)
                .background(JournalStyle(scheme).ink, in: Capsule())
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .keyboardShortcut("m", modifiers: [.command, .shift])
        .accessibilityIdentifier("new-memory")
    }
}

/// A landscape print tucked into a handwritten note. The artwork is decorative.
struct MemoryPrint: View {
    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 9)
                .fill(Color(red: 0.90, green: 0.84, blue: 0.72))
                .frame(width: 120, height: 131)
                .overlay(alignment: .top) {
                    VStack(alignment: .leading, spacing: 9) {
                        ForEach(0..<8, id: \.self) { i in
                            Capsule().fill(.black.opacity(0.14))
                                .frame(width: i.isMultiple(of: 3) ? 58 : 88, height: 2)
                        }
                    }.padding(.top, 21)
                }
                .rotationEffect(.degrees(-13))
                .offset(x: -23, y: -3)
            ZStack(alignment: .topTrailing) {
                Canvas { context, size in
                    let w = size.width, h = size.height
                    context.fill(Path(CGRect(origin: .zero, size: size)), with: .linearGradient(
                        Gradient(colors: [Color(red: 0.77, green: 0.86, blue: 0.83), Color(red: 1, green: 0.87, blue: 0.66)]),
                        startPoint: .zero, endPoint: CGPoint(x: 0, y: h * 0.8)))
                    context.fill(Path(ellipseIn: CGRect(x: w * 0.58, y: h * 0.18, width: 26, height: 26)),
                                 with: .color(Color(red: 0.95, green: 0.54, blue: 0.31)))
                    for (index, color) in [Color(red: 0.51, green: 0.67, blue: 0.60),
                                           Color(red: 0.24, green: 0.49, blue: 0.44),
                                           Color(red: 0.09, green: 0.30, blue: 0.26)].enumerated() {
                        let y = h * (0.50 + CGFloat(index) * 0.175)
                        var ridge = Path()
                        ridge.move(to: CGPoint(x: 0, y: h))
                        ridge.addLine(to: CGPoint(x: 0, y: y))
                        ridge.addCurve(to: CGPoint(x: w, y: y - 10),
                                       control1: CGPoint(x: w * 0.4, y: y + (index == 1 ? 36 : -39)),
                                       control2: CGPoint(x: w * 0.6, y: y + (index == 1 ? -33 : 37)))
                        ridge.addLine(to: CGPoint(x: w, y: h))
                        ridge.closeSubpath()
                        context.fill(ridge, with: .color(color))
                    }
                }
                .frame(width: 114, height: 96)
                .clipShape(RoundedRectangle(cornerRadius: 3))
                .padding(8).padding(.bottom, 17)
                .background(Color(red: 1, green: 0.99, blue: 0.95), in: RoundedRectangle(cornerRadius: 8))
                Image(systemName: "paperclip")
                    .font(.system(size: 26, weight: .light))
                    .foregroundStyle(Color(red: 0.43, green: 0.35, blue: 0.23))
                    .rotationEffect(.degrees(-35))
                    .offset(x: -11, y: -8)
            }
            .rotationEffect(.degrees(8))
            .offset(x: 24, y: 5)
            .shadow(color: .black.opacity(0.11), radius: 5, y: 3)
        }
        .frame(width: 200, height: 165)
        .accessibilityHidden(true)
    }
}

struct FirstMemory: View {
    let compose: () -> Void

    var body: some View {
        GeometryReader { proxy in
            ScrollView {
                VStack(spacing: 0) {
                    MemoryPrint().padding(.bottom, 24)
                    Text("What’s worth remembering?")
                        .font(.system(.largeTitle, design: .serif, weight: .medium))
                        .accessibilityAddTraits(.isHeader)
                        .padding(.bottom, 12)
                    Text("Start with a thought, a photo or a voice note.")
                        .font(.body)
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: 270)
                        .padding(.bottom, 26)
                    WriteButton(action: compose)
                }
                .multilineTextAlignment(.center)
                .frame(maxWidth: 354)
                .padding(24)
                .frame(maxWidth: .infinity, minHeight: proxy.size.height)
            }
            .scrollBounceBehavior(.basedOnSize)
        }
    }
}
