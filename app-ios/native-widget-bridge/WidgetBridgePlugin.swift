import Foundation
import Capacitor
import WidgetKit

// Ponte entre o app e o widget: recebe do JavaScript um resumo do dia e o deixa
// num espaço de dados compartilhado (App Group), que o widget lê por fora do app.
// Adicione este arquivo ao alvo principal "App" no Xcode (não ao alvo do widget).
let diaADiaAppGroup = "group.com.rubsongoldner.diaadia"

@objc(WidgetBridgePlugin)
public class WidgetBridgePlugin: CAPPlugin, CAPBridgedPlugin {
    public let identifier = "WidgetBridgePlugin"
    public let jsName = "WidgetBridge"
    public let pluginMethods: [CAPPluginMethod] = [
        CAPPluginMethod(name: "update", returnType: CAPPluginReturnPromise)
    ]

    @objc func update(_ call: CAPPluginCall) {
        guard let json = call.getString("json") else {
            call.reject("json ausente")
            return
        }
        guard let defaults = UserDefaults(suiteName: diaADiaAppGroup) else {
            call.reject("Grupo de app \(diaADiaAppGroup) não encontrado. Veja app-ios/widget/LEIA-ME.md.")
            return
        }
        defaults.set(json, forKey: "widgetSummary")
        WidgetCenter.shared.reloadAllTimelines()
        call.resolve()
    }
}
