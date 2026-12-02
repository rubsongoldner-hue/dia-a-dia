import WidgetKit
import SwiftUI

// Widget "Dia a Dia": mostra, de forma resumida, quantas tarefas de hoje faltam
// e quantas pedem atenção. Os dados vêm do app principal pela WidgetBridgePlugin,
// guardados num App Group — o widget nunca lê o app nem a internet sozinho.
// Adicione este arquivo ao alvo do widget no Xcode (não ao alvo "App").
private let diaADiaAppGroup = "group.com.rubsongoldner.diaadia"

// ---------- Dados ----------
struct PendingTask: Decodable {
    let t: String
    let hot: Bool
}

struct WidgetSummary: Decodable {
    let updated: String
    let pendingToday: Int
    let totalToday: Int
    let attention: Int
    let items: [PendingTask]
}

private func loadSummary() -> WidgetSummary? {
    guard let defaults = UserDefaults(suiteName: diaADiaAppGroup),
          let json = defaults.string(forKey: "widgetSummary"),
          let data = json.data(using: .utf8) else { return nil }
    return try? JSONDecoder().decode(WidgetSummary.self, from: data)
}

private func formatUpdated(_ iso: String) -> String {
    let parser = ISO8601DateFormatter()
    guard let date = parser.date(from: iso) else { return "" }
    let f = DateFormatter()
    f.locale = Locale(identifier: "pt_BR")
    f.dateFormat = "HH:mm"
    return "atualizado às \(f.string(from: date))"
}

// ---------- Linha do tempo ----------
struct DiaADiaEntry: TimelineEntry {
    let date: Date
    let summary: WidgetSummary?
}

struct DiaADiaProvider: TimelineProvider {
    func placeholder(in context: Context) -> DiaADiaEntry {
        DiaADiaEntry(date: Date(), summary: WidgetSummary(
            updated: "", pendingToday: 3, totalToday: 7, attention: 1,
            items: [PendingTask(t: "Exemplo de tarefa", hot: false)]))
    }

    func getSnapshot(in context: Context, completion: @escaping (DiaADiaEntry) -> Void) {
        completion(DiaADiaEntry(date: Date(), summary: context.isPreview ? placeholder(in: context).summary : loadSummary()))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<DiaADiaEntry>) -> Void) {
        let entry = DiaADiaEntry(date: Date(), summary: loadSummary())
        // O conteúdo só muda de verdade quando o app grava um novo resumo (e recarrega o widget na hora).
        // Esta linha do tempo é só uma rede de segurança, para não ficar parado por dias sem abrir o app.
        let next = Calendar.current.date(byAdding: .hour, value: 1, to: Date()) ?? Date().addingTimeInterval(3600)
        completion(Timeline(entries: [entry], policy: .after(next)))
    }
}

// ---------- Cores (acompanham o tema do sistema, como o app) ----------
private extension Color {
    static func diaADia(_ light: (Double, Double, Double), _ dark: (Double, Double, Double), _ scheme: ColorScheme) -> Color {
        let c = scheme == .dark ? dark : light
        return Color(.sRGB, red: c.0, green: c.1, blue: c.2, opacity: 1)
    }
}

// ---------- Visual ----------
struct DiaADiaWidgetView: View {
    @Environment(\.widgetFamily) private var family
    @Environment(\.colorScheme) private var scheme
    let entry: DiaADiaEntry

    private var ink: Color { .diaADia((0.086, 0.094, 0.102), (0.925, 0.929, 0.918), scheme) }
    private var muted: Color { .diaADia((0.50, 0.51, 0.50), (0.54, 0.55, 0.54), scheme) }
    private var accent: Color { .diaADia((0.118, 0.353, 0.267), (0.373, 0.710, 0.569), scheme) }
    private var wine: Color { .diaADia((0.635, 0.231, 0.314), (0.871, 0.541, 0.596), scheme) }
    private var bg: Color { .diaADia((0.980, 0.980, 0.973), (0.063, 0.071, 0.067), scheme) }

    var body: some View {
        let s = entry.summary
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text("HOJE")
                    .font(.system(size: 11, weight: .bold))
                    .tracking(0.6)
                    .foregroundStyle(accent)
                Spacer()
                if let s, s.attention > 0 {
                    Text("\(s.attention)")
                        .font(.system(size: 11, weight: .bold))
                        .padding(.horizontal, 6).padding(.vertical, 2)
                        .background(wine.opacity(0.16))
                        .foregroundStyle(wine)
                        .clipShape(Capsule())
                }
            }
            if let s {
                HStack(alignment: .firstTextBaseline, spacing: 5) {
                    Text("\(s.pendingToday)")
                        .font(.system(size: 32, weight: .bold, design: .rounded))
                        .foregroundStyle(ink)
                    Text(s.pendingToday == 1 ? "pendência" : "pendências")
                        .font(.system(size: 12))
                        .foregroundStyle(muted)
                }
                if family == .systemMedium {
                    Divider().padding(.vertical, 2)
                    ForEach(Array(s.items.prefix(3).enumerated()), id: \.offset) { _, item in
                        HStack(spacing: 6) {
                            Circle()
                                .strokeBorder(item.hot ? wine : muted, lineWidth: 1.4)
                                .frame(width: 7, height: 7)
                            Text(item.t)
                                .font(.system(size: 12.5))
                                .foregroundStyle(ink)
                                .lineLimit(1)
                        }
                    }
                    Spacer(minLength: 0)
                    Text(formatUpdated(s.updated))
                        .font(.system(size: 10))
                        .foregroundStyle(muted)
                } else {
                    Spacer(minLength: 0)
                }
            } else {
                Spacer(minLength: 2)
                Text("Abra o app")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(ink)
                Text("para carregar suas pendências")
                    .font(.system(size: 11.5))
                    .foregroundStyle(muted)
                Spacer(minLength: 0)
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .containerBackground(for: .widget) { bg }
    }
}

struct DiaADiaWidget: Widget {
    let kind: String = "DiaADiaWidget"
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: DiaADiaProvider()) { entry in
            DiaADiaWidgetView(entry: entry)
        }
        .configurationDisplayName("Dia a Dia")
        .description("Quantas tarefas estão pendentes hoje.")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}

@main
struct DiaADiaWidgetBundle: WidgetBundle {
    var body: some Widget {
        DiaADiaWidget()
    }
}
