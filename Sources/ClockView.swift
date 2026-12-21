import SwiftUI

// 丸い時計：0秒から切れずに伸びていく線と、0・15・30・45秒の小さな点
struct ClockView: View {
    @EnvironmentObject var vibe: VibeEngine
    @EnvironmentObject var store: ScheduleStore

    var body: some View {
        NavigationStack {
            VStack(spacing: 24) {
                TimelineView(.animation) { ctx in
                    ClockFace(date: ctx.date)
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
                CatView(line: vibe.catLine, width: 170)
                Spacer()
            }
            .padding(.top, 24)
            .navigationTitle("時計")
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
                            .font(.system(size: w * 0.25, weight: .medium, design: .rounded))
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
            }
            .frame(width: w, height: w)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .aspectRatio(1, contentMode: .fit)
    }
}
