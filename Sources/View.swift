import SwiftUI

struct MapperView: View {
    let state: Model
    @State private var renaming = false
    @State private var hovered: String?
    @State private var nickname = ""
    var running: Bool { state.router.enabled }
    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 14) {
                Image(systemName: "gamecontroller.fill").font(.title).foregroundStyle(.teal)
                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 7) {
                        Circle().fill(state.model.isEmpty ? Color.secondary : .green).frame(width: 8,height: 8)
                        if state.devices.count > 1 {
                            Menu(state.displayName) {
                                ForEach(state.devices.indices, id: \.self) { i in
                                    Button("\(i+1)  \(state.devices[i].model)") { state.attach(state.devices[i]) }
                                }
                            }.disabled(running)
                        } else {
                            Text(state.model.isEmpty ? "未检测到手柄" : (state.aliases[state.model] ?? "已连接手柄"))
                                .font(.headline).lineLimit(1)
                        }
                        if !state.model.isEmpty {
                            Button {
                                nickname = state.aliases[state.model] ?? ""
                                renaming = true
                            } label: { Image(systemName: "pencil") }
                                .buttonStyle(.plain).help("设置手柄别名").accessibilityLabel("设置手柄别名")
                                .popover(isPresented: $renaming) {
                                    VStack(alignment: .leading, spacing: 10) {
                                        Text("手柄别名").font(.headline)
                                        Text("系统标识相同的手柄共用此名称。留空恢复系统名称。")
                                            .font(.callout).foregroundStyle(.secondary)
                                        TextField("输入手柄名称", text: $nickname)
                                        HStack {
                                            Spacer()
                                            Button("取消") { renaming = false }
                                            Button("确定") { state.rename(nickname); renaming = false }
                                                .keyboardShortcut(.defaultAction)
                                        }
                                    }.padding().frame(width: 315)
                                }
                        }
                    }
                    if !state.model.isEmpty {
                        Text("系统模式 · " + state.model).font(.callout).foregroundStyle(.secondary).lineLimit(1)
                    }
                }
                Spacer()
                Text(running ? "启用 \(state.available) 键" : "已映射 \(state.profile.count) 键")
                    .foregroundStyle(.secondary).font(.callout)
                Button { state.refresh() } label: { Image(systemName: "arrow.clockwise") }
                    .help("刷新设备和权限").accessibilityLabel("刷新设备和权限")
                Toggle(running ? "已启用" : "已暂停", isOn: Binding(get: { running }, set: state.enable))
                    .toggleStyle(.switch).tint(.teal)
                    .disabled(!running && (state.available == 0 || state.blocked))
            }.padding(.horizontal, 18).padding(.vertical, 12)
            Divider()
            if state.buttons.isEmpty {
                ContentUnavailableView("等待手柄连接", systemImage: "cable.connector",
                    description: Text("请连接支持 GameController 的手柄，然后点击刷新。"))
            } else {
                HStack(spacing: 0) {
                    VStack(spacing: 10) {
                        HStack {
                            Text("盖世小鸡 · 启明星 2").font(.system(size: 16, weight: .semibold))
                            Text("示例").foregroundStyle(.secondary)
                            Spacer()
                            if !state.additionalButtons.isEmpty {
                                Menu("更多按键") {
                                    ForEach(state.additionalButtons, id: \.self) { id in
                                        Button(state.label(id) + " · " + (state.profile[id]?.label ?? (state.seen.contains(id) ? "已识别" : "待确认"))) {
                                            state.selectOnMap(id)
                                        }
                                    }
                                }.fixedSize()
                            }
                        }
                        ButtonGuide(state: state, hovered: $hovered)
                        Group {
                            if let id = hovered, state.buttons.contains(id) {
                                Text(state.label(id) + "  ·  " + (state.profile[id]?.label ?? "未设置"))
                                    .font(.headline).lineLimit(1).truncationMode(.middle)
                            } else {
                                HStack(spacing: 14) {
                                    Label("实按过", systemImage: "circle.fill")
                                    Label("已映射", systemImage: "checkmark.circle.fill")
                                    Label("草稿", systemImage: "pencil.circle.fill")
                                }.foregroundStyle(.secondary)
                            }
                        }.frame(height: 22)
                        Activity(state: state)
                    }.padding(16).frame(maxWidth: .infinity)
                    Divider()
                    Inspector(state: state).frame(width: 322).frame(maxHeight: .infinity)
                        .background(.background.opacity(0.55))
                }
            }
            if !state.error.isEmpty {
                Divider()
                Text(state.error).foregroundStyle(.red).padding(10)
            }
            Divider()
            HStack(spacing: 12) {
                Image(systemName: state.trusted ? "checkmark.shield.fill" : "lock.fill")
                    .foregroundStyle(state.trusted ? Color.green : Color.orange)
                VStack(alignment: .leading, spacing: 2) {
                    Text(state.trusted ? "键鼠已授权" : "键鼠需要辅助功能权限")
                        .fontWeight(.medium)
                    Text(state.trusted ? "启动应用无需授权" : "启动应用无需授权。使用键鼠请在辅助功能中开启 " + productName + "。").font(.callout).foregroundStyle(.secondary)
                }
                Spacer()
                if !state.trusted {
                    Button("定位应用") { NSWorkspace.shared.activateFileViewerSelecting([Bundle.main.bundleURL]) }
                        .help("在访达中显示应用，可拖入辅助功能列表")
                    Button("打开辅助功能…", action: state.openAccess)
                }
            }.padding(.horizontal, 18).padding(.vertical, 10)
        }.frame(minWidth: 720, minHeight: 490)
            .onChange(of: state.current) { renaming = false; hovered = nil }
    }
}

private struct Activity: View {
    let state: Model
    var running: Bool { state.router.enabled }
    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: state.lastInput.isEmpty ? "gamecontroller" : "waveform.path.ecg")
                .font(.title).foregroundStyle(.teal)
            VStack(alignment: .leading, spacing: 3) {
                Text(state.lastInput.isEmpty ? "点图或按实体键" :
                     "最近  ·  " + state.label(state.lastInput)).font(.headline)
                Text(running ? "暂停后可编辑" : "暂停中，按键只选中")
                    .font(.callout).foregroundStyle(.secondary)
            }
            Spacer()
            VStack(alignment: .trailing, spacing: 3) {
                Text("\(state.seen.count) 键").font(.headline.monospacedDigit())
                Text("实测 · \(state.presses) 次").font(.callout).foregroundStyle(.secondary)
            }
        }.padding(10).background(Color.teal.opacity(0.10), in: RoundedRectangle(cornerRadius: 14))
    }
}

private struct Inspector: View {
    @Bindable var state: Model
    @State private var monitor: Any?
    @State private var recordingError = ""
    private var running: Bool { state.router.enabled }

    var body: some View {
        Group {
            if state.selected.isEmpty {
                ContentUnavailableView("选择一个按键", systemImage: "hand.tap",
                    description: Text("点击手柄图或按下实体键，在这里设置操作。"))
            } else {
                editor
            }
        }
            .onDisappear { stopRecording() }
            .onChange(of: state.selected) { stopRecording() }
            .onChange(of: state.current) { stopRecording() }
            .onChange(of: state.draft.kind) { stopRecording() }
            .onChange(of: running) { stopRecording() }
            .onReceive(NotificationCenter.default.publisher(for: NSApplication.didResignActiveNotification)) { _ in
                stopRecording()
            }
    }

    private func stopRecording() {
        if let monitor { NSEvent.removeMonitor(monitor) }
        monitor = nil
        recordingError = ""
    }

    private func record() {
        if monitor != nil { stopRecording(); return }
        let id = state.selected
        monitor = NSEvent.addLocalMonitorForEvents(matching: [.keyDown, .leftMouseDown]) { event in
            guard event.type == .keyDown, !running, state.selected == id,
                  event.keyCode != 53 else {
                stopRecording()
                return event.type == .keyDown ? nil : event
            }
            guard let value = recordedKey(event.keyCode, event.modifierFlags) else {
                recordingError = "暂不支持此键，请重试或按 Esc 取消"
                return nil
            }
            state.draft = value
            stopRecording()
            return nil
        }
    }

    var editor: some View {
        let id = state.selected
        let saved = state.profile[id]
        let edited = state.drafts[state.model]?[id] != nil
        return VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text(state.label(id)).font(.title2.bold()).lineLimit(2).layoutPriority(1)
                Spacer()
                if !running, let url = state.spotify,
                   state.draft.kind != .app || state.draft.path != url.path {
                    Button("填入 Spotify") { state.draft = Action(kind: .app, path: url.path) }
                        .help("填入启动应用草稿，保存后生效")
                }
            }
            ScrollView {
                VStack(alignment: .leading, spacing: 10) {
                    Text(PadKey.hint(id)).foregroundStyle(.secondary).fixedSize(horizontal:false,vertical:true)
                    HStack {
                        if let saved, !state.permitted(saved) {
                            Image(systemName:"lock.fill").foregroundStyle(.orange)
                        }
                        Text(saved.map { "已保存 · " + $0.label } ?? "尚未设置")
                            .font(.headline).lineLimit(2).truncationMode(.middle)
                        Spacer()
                        if edited { Text("草稿").foregroundStyle(.orange) }
                    }
                    Divider()
                    if running {
                        Button("暂停并编辑") { state.enable(false) }.controlSize(.large)
                        if let saved, saved.kind == .app {
                            Button("试运行 · 打开 " + saved.label, action: state.testLaunch)
                        }
                    } else {
                        fields
                    }
                }.frame(maxWidth:.infinity,alignment:.leading).padding(3)
            }
            if !running {
                Divider()
                HStack {
                    Button("清除映射",role:.destructive) { state.save(nil) }
                        .disabled(saved == nil)
                    if edited {
                        Button("撤销") { state.drafts[state.model]?[id] = nil }
                    }
                    Spacer()
                    Button("保存映射") { state.save(state.draft) }.buttonStyle(.borderedProminent)
                        .disabled(!state.draft.valid || state.draft == saved)
                }.disabled(state.blocked)
            }
        }.padding(16)
    }

    @ViewBuilder var fields: some View {
        Picker("操作", selection: $state.draft.kind) {
            ForEach(Kind.allCases, id: \.self) { Text($0.rawValue).tag($0) }
        }.pickerStyle(.segmented).labelsHidden()
        switch state.draft.kind {
        case .key:
            HStack {
                Button(monitor == nil ? "录制快捷键" : "请按快捷键 · Esc 取消", action: record)
                Text(state.draft.label).font(.title3.bold()).lineLimit(1)
            }
            if !recordingError.isEmpty { Text(recordingError).foregroundStyle(.red) }
            HStack {
                Text("主键")
                KeyMenu(selection: $state.draft.key)
                    .frame(maxWidth: .infinity)
            }
            LazyVGrid(columns: [GridItem(.flexible()),GridItem(.flexible())],
                      alignment: .leading, spacing: 8) {
                ForEach(modifiers.indices, id: \.self) { i in
                    Toggle(modifiers[i], isOn: Binding(get: { state.draft.mask & (1 << i) != 0 },
                        set: { on in
                            if on { state.draft.mask |= 1 << i }
                            else { state.draft.mask &= ~(1 << i) }
                        }))
                }
            }
            Text("发送到前台应用或系统。").font(.callout).foregroundStyle(.secondary)
        case .mouse:
            Picker("鼠标按钮", selection: $state.draft.mouse) {
                ForEach(mouseNames.indices, id: \.self) { Text(mouseNames[$0]).tag($0) }
            }
            Text("在当前指针位置按下，松开手柄按钮时释放。").foregroundStyle(.secondary)
        case .app:
            if !state.draft.path.isEmpty {
                HStack {
                    Image(nsImage: AppArtwork.icon(state.draft.path))
                        .resizable().frame(width:42,height:42)
                    Text(state.draft.label).font(.title3.bold()).lineLimit(2)
                }
                Text(state.draft.path).textSelection(.enabled).foregroundStyle(.secondary)
            }
            Button("选择应用…") { state.chooseApp() }.controlSize(.large)
        }
    }
}

struct ControllerPanel: View {
    @Bindable var state: Model
    let openEditor: () -> Void
    private var enabled: Bool { state.router.enabled }

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Image(systemName: "gamecontroller")
                Text(state.displayName.isEmpty ? "PadActions" : state.displayName)
                    .lineLimit(1)
                Spacer()
                Button { state.refresh() } label: { Image(systemName: "arrow.clockwise") }
                    .help("刷新设备和权限").accessibilityLabel("刷新设备和权限")
                Toggle("启用映射", isOn: Binding(get: { enabled }, set: state.enable))
                    .toggleStyle(.switch).labelsHidden()
                    .disabled(!enabled && (state.available == 0 || state.blocked))
            }
            .padding(.horizontal, 12).frame(height: 42)
            Divider()
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    if state.buttons.isEmpty {
                        Label("等待手柄连接", systemImage: "cable.connector")
                        Text("连接手柄后，点右上角刷新。").padding(.top, 6).foregroundStyle(.secondary)
                    } else {
                        Text(enabled ? "已启用 · \(state.available) 键" : "已暂停 · 已映射 \(state.profile.count) 键")
                            .foregroundStyle(.secondary).padding(.bottom, 6)
                        ForEach(state.visibleButtons, id: \.self) { id in
                            Button {
                                state.selected = id
                                openEditor()
                            } label: {
                                HStack {
                                    Text(state.label(id))
                                    Spacer()
                                    Text(state.profile[id]?.label ?? "未映射").foregroundStyle(.secondary)
                                    Image(systemName: "chevron.right").foregroundStyle(.secondary)
                                }
                                .lineLimit(1).frame(height: 32).contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    if !state.error.isEmpty { Text(state.error).foregroundStyle(.red) }
                }
                .frame(maxWidth: .infinity, alignment: .leading).padding(12)
            }
            Divider()
            HStack {
                Button(action: openEditor) { Label("编辑映射", systemImage: "slider.horizontal.3") }
                Spacer()
                Button { NSApp.terminate(nil) } label: { Image(systemName: "power") }
                    .buttonStyle(.borderless).frame(width: 30, height: 30)
                    .help("退出 PadActions").accessibilityLabel("退出 PadActions")
            }
            .padding(.horizontal, 12).frame(height: 42)
        }
        .frame(width: 300, height: 480)
    }
}


private enum AppArtwork {
    static let cache = NSCache<NSString, NSImage>()
    static func icon(_ path: String) -> NSImage {
        if let image = cache.object(forKey: path as NSString) { return image }
        let image = NSWorkspace.shared.icon(forFile: path)
        cache.countLimit = 8
        cache.setObject(image, forKey: path as NSString)
        return image
    }
}


// Build the native list once. Reuse its menu across controller selections.
private struct KeyMenu: NSViewRepresentable {
    @Binding var selection: String

    final class Coordinator: NSObject {
        var selection: Binding<String>
        init(_ selection: Binding<String>) { self.selection = selection }
        @objc func pick(_ sender: NSPopUpButton) {
            if let key = sender.titleOfSelectedItem { selection.wrappedValue = key }
        }
    }
    func makeCoordinator() -> Coordinator { Coordinator($selection) }
    func makeNSView(context: Context) -> NSPopUpButton {
        let menu = NSPopUpButton()
        menu.addItems(withTitles: sortedKeyNames)
        menu.setAccessibilityLabel("主键")
        menu.target = context.coordinator
        menu.action = #selector(Coordinator.pick(_:))
        return menu
    }
    func updateNSView(_ menu: NSPopUpButton, context: Context) {
        context.coordinator.selection = $selection
        if menu.titleOfSelectedItem != selection { menu.selectItem(withTitle: selection) }
    }
}

func makeEditorWindow(state: Model) -> NSWindow {
    let frame = NSRect(x: 0, y: 0, width: 1040, height: 680)
    let window = NSWindow(contentRect: frame,
                          styleMask: [.titled, .closable, .miniaturizable, .resizable],
                          backing: .buffered, defer: false)
    let host = NSHostingView(rootView: MapperView(state: state))
    host.sizingOptions = []
    host.frame = frame
    window.contentMinSize = NSSize(width: 720, height: 490)
    window.contentView = host
    window.isReleasedWhenClosed = false
    window.title = productName
    return window
}
