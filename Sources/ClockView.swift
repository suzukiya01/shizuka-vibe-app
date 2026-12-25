import SwiftUI

// 丸い時計：0秒から切れずに伸びていく線と、0・15・30・45秒の小さな点
struct ClockView: View {
    @EnvironmentObject var vibe: VibeEngine
    @EnvironmentObject var store: ScheduleStore
    @State private var showSettings = false

    var body: some View {
        NavigationStack {
            VStack(spacing: 24) {
                TimelineView(.animation) { ctx in
                    ClockFace(date: ctx.date, catLine: vibe.catLine)
                }
                .frame(maxWidth: 360)
                .padding(.horizontal, 32)
                Button {
                    vibe.tellTime()
                } label: {
                    Label("振動で時刻を伝える", systemImage: "hand.tap")
                        .font(.headline)
                        .frame(maxWidth: .infinity, minHeight: 50)
                }
                .buttonStyle(.bordered)
                .padding(.horizontal, 32)
                if let n = store.nextText {
                    Text(n)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
                Spacer()
            }
            .padding(.top, 24)
            .navigationTitle("時計")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        showSettings = true
                    } label: {
                        Image(systemName: "gearshape")
                    }
                    .accessibilityLabel("設定")
                }
            }
            .sheet(isPresented: $showSettings) {
                SettingsView()
                    .environmentObject(vibe)
            }
            .onAppear {
                if vibe.catLine.isEmpty {
                    vibe.catLine = vibe.catIdle
                }
            }
        }
    }
}

struct ClockFace: View {
    let date: Date
    var catLine: String = ""

    private static let hmFmt: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "H:mm"
        return f
    }()

    private static let ssFmt: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "ss"
        return f
    }()

    private static let dayFmt: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "ja_JP")
        f.dateFormat = "M月d日（E）"
        return f
    }()

    var body: some View {
        let sec = Double(Calendar.current.component(.second, from: date))
            + date.timeIntervalSince1970.truncatingRemainder(dividingBy: 1)
        GeometryReader { geo in
            let w = min(geo.size.width, geo.size.height)
            let lw = w * 0.05
            ZStack {
                Circle()
                    .stroke(Theme.track, lineWidth: lw)
                Circle()
                    .trim(from: 0, to: sec / 60)
                    .stroke(Theme.accent, style: StrokeStyle(lineWidth: lw, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                ForEach(0..<4, id: \.self) { i in
                    Circle()
                        .fill(Color.secondary.opacity(0.55))
                        .frame(width: lw * 0.32, height: lw * 0.32)
                        .offset(y: -(w / 2 + lw * 0.95))
                        .rotationEffect(.degrees(Double(i) * 90))
                }
                VStack(spacing: 6) {
                    HStack(alignment: .firstTextBaseline, spacing: 4) {
                        Text(ClockFace.hmFmt.string(from: date))
                            .font(.system(size: w * 0.23, weight: .medium, design: .rounded))
                            .monospacedDigit()
                        Text(ClockFace.ssFmt.string(from: date))
                            .font(.system(size: w * 0.09, weight: .light, design: .rounded))
                            .monospacedDigit()
                            .foregroundStyle(.secondary)
                    }
                    Text(ClockFace.dayFmt.string(from: date))
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
                .offset(y: -w * 0.15)
                // 丸い時計の中、日付の下で寝ている猫
                SleepingCat(line: catLine, width: w * 0.34)
                    .offset(y: w * 0.5 - w * 0.08 - w * 0.34 * 0.319)
            }
            .frame(width: w, height: w)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .aspectRatio(1, contentMode: .fit)
    }
}

// 時計の中で寝ている猫。しゃべる時だけ頭の上に吹き出し、待機中は小さく「Zzz…」
struct SleepingCat: View {
    let line: String
    let width: CGFloat

    var body: some View {
        if let img = CatArt.image {
            Image(uiImage: img)
                .resizable()
                .scaledToFit()
                .frame(width: width)
                .accessibilityLabel("ねむそうな猫")
                .overlay(alignment: .top) {
                    bubble
                        .fixedSize()
                        .alignmentGuide(.top) { d in d[.bottom] }
                        .alignmentGuide(HorizontalAlignment.center) { d in d[.leading] }
                        .offset(x: line == "Zzz…" ? width * 0.3 : 0, y: width * 0.638 * 0.14)
                        .opacity(line.isEmpty ? 0 : 1)
                        .animation(.easeOut(duration: 0.3), value: line)
                }
        }
    }

    @ViewBuilder
    private var bubble: some View {
        if line == "Zzz…" {
            Text(line)
                .font(.footnote)
                .foregroundStyle(.secondary)
        } else {
            Text(line.isEmpty ? " " : line)
                .font(.footnote.bold())
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .background(
                    Capsule().fill(Color(.secondarySystemBackground))
                        .shadow(color: .black.opacity(0.08), radius: 5, y: 2)
                )
        }
    }
}
