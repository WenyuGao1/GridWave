import SwiftUI
import Combine
import AppKit

/// The status item lives for the whole application, independent of any window scene.
@MainActor final class StatusBar:NSObject,NSApplicationDelegate {
    static weak var active:StatusBar?
    private var item:NSStatusItem?
    private let panel = NSPopover()
    private var bag = Set<AnyCancellable>()
    private let model = Monitor.shared
    var openWindow:OpenWindowAction?
    override init() {
        super.init()
        Self.active = self
    }
    func applicationDidFinishLaunching(_ notification:Notification) {
        Self.active = self
        panel.behavior = .transient
        panel.animates = true
        model.objectWillChange.receive(on:RunLoop.main).sink { [weak self] _ in self?.update() }.store(in:&bag)
        Timer.publish(every:300,tolerance:15,on:.main,in:.common).autoconnect().sink { [weak self] _ in
            Task { await self?.model.tick();self?.update() }
        }.store(in:&bag)
        NSWorkspace.shared.notificationCenter.publisher(for:NSWorkspace.didWakeNotification).sink { [weak self] _ in
            Task { @MainActor in await self?.model.tick();self?.update() }
        }.store(in:&bag)
        update()
    }
    func applicationShouldTerminateAfterLastWindowClosed(_ sender:NSApplication) -> Bool { false }
    func update() {
        guard model.showMenu else {
            panel.close()
            if let item { NSStatusBar.system.removeStatusItem(item) }
            item = nil
            return
        }
        if item == nil {
            let status = NSStatusBar.system.statusItem(withLength:NSStatusItem.variableLength)
            status.button?.target = self
            status.button?.action = #selector(toggle)
            status.button?.font = NSFont.monospacedDigitSystemFont(ofSize:NSFont.systemFontSize,weight:.regular)
            item = status
        }
        item?.button?.title = model.menuText
        item?.button?.toolTip = "GridWave · "+model.menuZone.title+" · "+L(model.metric.id)
    }
    @objc func toggle() {
        guard let button = item?.button else { return }
        if panel.isShown { panel.performClose(nil);return }
        let style = prefs.string(forKey:"appearance")
        let theme:ColorScheme? = style == "light" ? .light : style == "dark" ? .dark : nil
        panel.contentViewController = NSHostingController(rootView:MenuPanel(model:model).preferredColorScheme(theme).environment(\.locale,Locale(identifier:language)))
        panel.show(relativeTo:button.bounds,of:button,preferredEdge:.minY)
        panel.contentViewController?.view.window?.makeKey()
    }
    func open(_ page:Page) {
        panel.close()
        if page == .home { model.choose(model.menuID) }
        model.page = page
        openWindow?(id:"monitor")
        NSApp.activate(ignoringOtherApps:true)
    }
}
