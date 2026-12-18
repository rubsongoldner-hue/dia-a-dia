import WidgetKit
import SwiftUI

// Widget "Dia a Dia": mostra as tarefas de hoje que faltam.
// Ele busca os dados direto no seu Google Drive, pelo mesmo script da sincronização do app,
// então se atualiza sozinho (a cada ~30 min), mesmo sem abrir o app.
// O endereço e a chave do script ficam em Config.swift, que é gerado no Mac e não vai para o GitHub
// (veja app-ios/widget/instalar-widget.py).

// ---------- Dados ----------
struct WTask: Codable, Hashable {
    let t: String
    let time: String?
    let hot: Bool
}

struct WSummary: Codable {
    let day: String
    let pending: Int
    let done: Int
    let attention: Int
    let items: [WTask]
    let updated: Date
}

private func todayKey(_ d: Date = Date()) -> String {
    let f = DateFormatter()
    f.calendar = Calendar(identifier: .gregorian)
    f.locale = Locale(identifier: "en_US_POSIX")
    f.dateFormat = "yyyy-MM-dd"
    return f.string(from: d)
}

// Resume o dia a partir do JSON salvo no Drive ({ rev, data: { days, lists, ... } }).
private func summarize(_ root: [String: Any]) -> WSummary? {
    guard let data = root["data"] as? [String: Any] else { return nil }
    let key = todayKey()
    let days = data["days"] as? [String: Any] ?? [:]
    let day = days[key] as? [String: Any] ?? [:]
    let items = (day["items"] as? [[String: Any]] ?? []).filter { $0["moved"] == nil }
    let pend = items.filter { !($0["done"] as? Bool ?? false) }
    let done = items.count - pend.count

    // Prazos vencidos ou para hoje, em qualquer dia ou lista, ainda não feitos.
    var attention = 0
    var all: [[String: Any]] = []
    for (_, v) in days { all += ((v as? [String: Any])?["items"] as? [[String: Any]]) ?? [] }
    for l in data["lists"] as? [[String: Any]] ?? [] { all += (l["items"] as? [[String: Any]]) ?? [] }
    for i in all where !(i["done"] as? Bool ?? false) && i["moved"] == nil {
        if let due = i["due"] as? String, !due.isEmpty, due <= key { attention += 1 }
    }

    let sorted = pend.sorted { a, b in
        let ta = a["time"] as? String, tb = b["time"] as? String
        switch (ta, tb) {
        case let (x?, y?): return x < y
        case (_?, nil): return true
        default: return false
        }
    }
    let tasks = sorted.prefix(6).map { i -> WTask in
        let urgent = (i["urgent"] as? Int ?? 0) != 0 || (i["urgent"] as? Bool ?? false)
        let due = i["due"] as? String
        return WTask(t: i["t"] as? String ?? "", time: i["time"] as? String, hot: urgent || (due != nil && due! <= key))
    }
    return WSummary(day: key, pending: pend.count, done: done, attention: attention, items: Array(tasks), updated: Date())
}

private let cacheKey = "diaadia.widget.summary"

private func cached() -> WSummary? {
    guard let d = UserDefaults.standard.data(forKey: cacheKey),
          let s = try? JSONDecoder().decode(WSummary.self, from: d), s.day == todayKey() else { return nil }
    return s
}

private func fetchSummary() async -> WSummary? {
    var comps = URLComponents(string: DiaADiaConfig.scriptURL)
    comps?.queryItems = [URLQueryItem(name: "key", value: DiaADiaConfig.key),
                         URLQueryItem(name: "t", value: String(Int(Date().timeIntervalSince1970)))]
    guard let url = comps?.url else { return cached() }
    var req = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 20)
    req.httpMethod = "GET"
    do {
        let (data, _) = try await URLSession.shared.data(for: req)
        guard let root = try JSONSerialization.jsonObject(with: data) as? [String: Any],
              let s = summarize(root) else { return cached() }
        if let enc = try? JSONEncoder().encode(s) { UserDefaults.standard.set(enc, forKey: cacheKey) }
        return s
    } catch {
        return cached()
    }
}

// ---------- Linha do tempo ----------
struct DiaADiaEntry: TimelineEntry {
    let date: Date
    let summary: WSummary?
}

struct DiaADiaProvider: TimelineProvider {
    static let sample = WSummary(day: todayKey(), pending: 4, done: 2, attention: 1, items: [
        WTask(t: "Reunião com cliente", time: "15:00", hot: false),
        WTask(t: "Petição de aditivo", time: nil, hot: true),
        WTask(t: "Academia", time: nil, hot: false),
        WTask(t: "Ligar para o banco", time: nil, hot: false)
    ], updated: Date())

    func placeholder(in context: Context) -> DiaADiaEntry { DiaADiaEntry(date: Date(), summary: Self.sample) }

    func getSnapshot(in context: Context, completion: @escaping (DiaADiaEntry) -> Void) {
        if context.isPreview { completion(placeholder(in: context)); return }
        Task { completion(DiaADiaEntry(date: Date(), summary: await fetchSummary())) }
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<DiaADiaEntry>) -> Void) {
        Task {
            let s = await fetchSummary()
            let now = Date()
            var next = Calendar.current.date(byAdding: .minute, value: 30, to: now) ?? now.addingTimeInterval(1800)
            // Na virada do dia, atualiza logo depois da meia-noite.
            if let midnight = Calendar.current.nextDate(after: now, matching: DateComponents(hour: 0, minute: 1), matchingPolicy: .nextTime), midnight < next { next = midnight }
            completion(Timeline(entries: [DiaADiaEntry(date: now, summary: s)], policy: .after(next)))
        }
    }
}

// ---------- Visual (mesmas cores do app: azul e roxo) ----------
private let blue = Color(red: 0.165, green: 0.471, blue: 0.839)
private let violet = Color(red: 0.384, green: 0.314, blue: 0.839)
private let grad = LinearGradient(colors: [blue, violet], startPoint: .topLeading, endPoint: .bottomTrailing)
private let wine = Color(red: 0.82, green: 0.30, blue: 0.40)

struct Logo: View {
    var size: CGFloat = 22
    var body: some View {
        RoundedRectangle(cornerRadius: size * 0.3, style: .continuous)
            .fill(grad)
            .frame(width: size, height: size)
            .overlay(Image(systemName: "checkmark").font(.system(size: size * 0.5, weight: .heavy)).foregroundStyle(.white))
    }
}

struct TaskRow: View {
    let task: WTask
    var body: some View {
        HStack(spacing: 8) {
            Circle()
                .strokeBorder(task.hot ? wine : Color.secondary.opacity(0.55), lineWidth: 1.6)
                .frame(width: 13, height: 13)
            Text(task.t)
                .font(.system(size: 13.5, weight: .medium))
                .lineLimit(1)
            Spacer(minLength: 4)
            if let time = task.time {
                Text(time)
                    .font(.system(size: 11.5, weight: .semibold).monospacedDigit())
                    .foregroundStyle(blue)
            }
        }
    }
}

struct DiaADiaWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let entry: DiaADiaEntry

    private var weekday: String {
        let f = DateFormatter(); f.locale = Locale(identifier: "pt_BR"); f.dateFormat = "EEEE"
        let w = f.string(from: entry.date)
        return w.prefix(1).uppercased() + w.dropFirst()
    }
    private var dayNum: String {
        let f = DateFormatter(); f.locale = Locale(identifier: "pt_BR"); f.dateFormat = "d 'de' MMM"
        return f.string(from: entry.date)
    }

    var body: some View {
        Group {
            if let s = entry.summary {
                switch family {
                case .systemSmall: small(s)
                case .systemLarge: list(s, max: 6)
                default: list(s, max: 3)
                }
            } else {
                VStack(alignment: .leading, spacing: 6) {
                    Logo()
                    Spacer(minLength: 0)
                    Text("Sem conexão").font(.system(size: 15, weight: .semibold))
                    Text("Abra o Dia a Dia ou confira a internet.").font(.system(size: 12)).foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            }
        }
        .containerBackground(for: .widget) {
            ZStack {
                Color(uiColor: .systemBackground)
                LinearGradient(colors: [blue.opacity(0.10), violet.opacity(0.06), .clear], startPoint: .topLeading, endPoint: .bottomTrailing)
            }
        }
    }

    @ViewBuilder private func small(_ s: WSummary) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Logo()
                Spacer()
                if s.attention > 0 {
                    Label("\(s.attention)", systemImage: "exclamationmark.triangle.fill")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundStyle(wine)
                }
            }
            Spacer(minLength: 0)
            Text("\(s.pending)")
                .font(.system(size: 40, weight: .bold, design: .rounded))
                .foregroundStyle(grad)
                .contentTransition(.numericText())
            Text(s.pending == 0 ? "tudo feito hoje" : (s.pending == 1 ? "tarefa para hoje" : "tarefas para hoje"))
                .font(.system(size: 12.5, weight: .medium))
                .foregroundStyle(.secondary)
            if let first = s.items.first {
                Text(first.t)
                    .font(.system(size: 12, weight: .semibold))
                    .lineLimit(1)
                    .padding(.top, 6)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    @ViewBuilder private func list(_ s: WSummary, max: Int) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .center, spacing: 8) {
                Logo()
                VStack(alignment: .leading, spacing: 0) {
                    Text(weekday).font(.system(size: 13, weight: .bold))
                    Text(dayNum).font(.system(size: 11, weight: .medium)).foregroundStyle(.secondary)
                }
                Spacer()
                VStack(alignment: .trailing, spacing: 0) {
                    Text("\(s.pending)").font(.system(size: 22, weight: .bold, design: .rounded)).foregroundStyle(grad)
                    Text(s.done > 0 ? "\(s.done) feita\(s.done == 1 ? "" : "s")" : "pendentes")
                        .font(.system(size: 10.5, weight: .medium)).foregroundStyle(.secondary)
                }
            }
            if s.items.isEmpty {
                Spacer(minLength: 0)
                Label("Tudo feito por hoje", systemImage: "sparkles")
                    .font(.system(size: 13.5, weight: .semibold))
                    .foregroundStyle(blue)
                Spacer(minLength: 0)
            } else {
                ForEach(Array(s.items.prefix(max)), id: \.self) { TaskRow(task: $0) }
                if s.pending > max {
                    Text("+ \(s.pending - max) mais").font(.system(size: 11, weight: .semibold)).foregroundStyle(.secondary)
                }
                Spacer(minLength: 0)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }
}

struct DiaADiaWidget: Widget {
    let kind: String = "DiaADiaWidget"
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: DiaADiaProvider()) { entry in
            DiaADiaWidgetView(entry: entry)
        }
        .configurationDisplayName("Dia a Dia")
        .description("Suas tarefas de hoje, sempre à vista.")
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge])
    }
}

@main
struct DiaADiaWidgetBundle: WidgetBundle {
    var body: some Widget {
        DiaADiaWidget()
    }
}
