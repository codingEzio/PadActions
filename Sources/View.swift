import SwiftUI

struct MapperView: View {
    @ObservedObject var state: Model
    @State private var monitor: Any?
    @State private var recordingError = ""
    @State var showGuide = true
    @State private var renaming = false
    @State private var nickname = ""
    var running: Bool { state.router.enabled }
    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 14) {
                if let url = Bundle.main.url(forResource: productName, withExtension: "icns"),
                   let icon = NSImage(contentsOf: url) {
                    Image(nsImage: icon).resizable().frame(width: 44, height: 44)
                        .clipShape(RoundedRectangle(cornerRadius: 11))
                } else {
                    Image(systemName: "gamecontroller.fill").font(.largeTitle).foregroundStyle(.teal)
                }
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
                                            .font(.caption).foregroundStyle(.secondary)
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
                        Text("系统模式 · " + state.model).font(.caption).foregroundStyle(.secondary).lineLimit(1)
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
                    sidebar.frame(width: 265)
                    Divider()
                    ScrollView {
                        VStack(alignment: .leading, spacing: 16) {
                            activity
                            HStack {
                                Button(showGuide ? "收起按键图" : "显示按键图") { showGuide.toggle() }
                                    .buttonStyle(.link)
                                Spacer()
                                if !state.selected.isEmpty {
                                    Button(running ? "暂停并编辑" : "编辑选中键") { state.enable(false); showGuide = false }
                                }
                            }
                            if showGuide { ButtonGuide(state: state) }
                            if !state.selected.isEmpty {
                                editor.id(state.selected)
                            }
                        }.padding(18)
                    }.frame(maxWidth: .infinity)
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
                    Text(state.trusted ? "键盘和鼠标已授权" : "键盘和鼠标需要辅助功能权限")
                        .fontWeight(.medium)
                    Text(state.trusted ? "启动应用无需授权" : "启动应用无需授权。要使用键鼠，请在辅助功能中添加并开启 \(productName)。")
                        .font(.caption).foregroundStyle(.secondary)
                }
                Spacer()
                if !state.trusted {
                    Button("定位应用") { NSWorkspace.shared.activateFileViewerSelecting([Bundle.main.bundleURL]) }
                        .help("在访达中显示应用，可拖入辅助功能列表")
                    Button("打开辅助功能…", action: state.openAccess)
                }
            }.padding(.horizontal, 18).padding(.vertical, 10)
        }.frame(minWidth: 720, minHeight: 490)
            .onDisappear { stopRecording() }
            .onChange(of: state.selected) { stopRecording() }
            .onChange(of: state.current) { stopRecording(); renaming = false }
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

    var activity: some View {
        HStack(spacing: 12) {
            Image(systemName: state.lastInput.isEmpty ? "gamecontroller" : "waveform.path.ecg")
                .font(.title).foregroundStyle(.teal)
            VStack(alignment: .leading, spacing: 3) {
                Text(state.lastInput.isEmpty ? "按一下手柄上的任意键" :
                     "最近按键  ·  " + state.label(state.lastInput)).font(.headline)
                Text(running ? "正在监听当前手柄 · 暂停后可编辑" : "自动跟随正在使用的手柄 · 按键即选中")
                    .font(.caption).foregroundStyle(.secondary)
            }
            Spacer()
            VStack(alignment: .trailing, spacing: 3) {
                Text("\(state.seen.count) 键").font(.headline.monospacedDigit())
                Text("实测 · \(state.presses) 次").font(.caption).foregroundStyle(.secondary)
            }
        }.padding(13).background(Color.teal.opacity(0.10), in: RoundedRectangle(cornerRadius: 14))
    }

    var sidebar: some View {
        ScrollViewReader { reader in
            ScrollView {
                LazyVStack(spacing: 3) {
                    ForEach(state.visibleButtons, id: \.self) { id in
                        Button { state.selected = id; if !running { showGuide = false } } label: {
                            HStack {
                                Circle().fill(state.router.held.contains(id) ? Color.teal : (state.seen.contains(id) ? Color.green : Color.secondary.opacity(0.2)))
                                    .frame(width: 7, height: 7)
                                Text(state.label(id)).fontWeight(.medium).layoutPriority(1)
                                Spacer()
                                if !running && state.drafts[state.model]?[id] != nil {
                                    Image(systemName: "pencil").help("有未保存草稿")
                                }
                                if let action = state.profile[id] {
                                    if !state.permitted(action) {
                                        Image(systemName: "lock.fill").foregroundStyle(.orange).help("等待辅助功能授权")
                                    }
                                    Text(action.label).font(.callout.weight(.medium))
                                        .padding(.horizontal, 7).padding(.vertical, 2)
                                        .background(.teal.opacity(0.14), in: Capsule())
                                } else {
                                    Text("未设置").font(.caption).foregroundStyle(.secondary)
                                }
                            }.lineLimit(1).padding(10).contentShape(Rectangle())
                        }.buttonStyle(.plain).id(id)
                            .background(state.selected == id ? Color.teal.opacity(0.17) : .clear,
                                        in: RoundedRectangle(cornerRadius: 8))
                    }
                    if state.buttons.contains("Touchpad Button") && !state.seen.contains("Touchpad Button") && state.profile["Touchpad Button"] == nil {
                        Toggle("显示未确认的触控板事件", isOn: $state.showAll)
                            .font(.caption).foregroundStyle(.secondary).padding(10)
                    }
                }.padding(10)
            }.onAppear { reader.scrollTo(state.selected) }
            .onChange(of: state.selected) { _, id in reader.scrollTo(id) }
        }.background(.quaternary.opacity(0.35))
    }

    var editor: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text(state.label(state.selected)).font(.title.bold())
                Spacer()
                if !running, let url = state.spotify {
                    Button { state.draft = Action(kind: .app, path: url.path) } label: {
                        Label("绑定 Spotify", systemImage: "music.note")
                    }.help("填入 Spotify，保存后生效")
                }
            }
            if !running {
                if !showGuide { Text(PadKey.hint(state.selected)).font(.callout).foregroundStyle(.secondary) }
                Text("已保存操作   \(state.profile[state.selected]?.label ?? "无")").foregroundStyle(.secondary)
            }
            if running, let action = state.profile[state.selected] {
                if action.kind == .app {
                    HStack {
                        Image(nsImage: NSWorkspace.shared.icon(forFile: action.path)).resizable().frame(width: 34,height: 34)
                        Text(action.label).font(.headline)
                        Spacer()
                        Button("试运行 · 打开 \(action.label)", action: state.testLaunch)
                            .buttonStyle(.borderedProminent).tint(.teal)
                    }
                } else if !state.permitted(action) {
                    Text("此映射等待授权").foregroundStyle(.orange)
                }
            }
            if !running {
                Picker("操作", selection: $state.draft.kind) {
                    ForEach(Kind.allCases, id: \.self) { Text($0.rawValue).tag($0) }
                }.pickerStyle(.segmented).labelsHidden()
                switch state.draft.kind {
                case .key:
                    HStack {
                        Button(monitor == nil ? "录制快捷键" : "请按快捷键 · Esc 取消", action: record)
                        Text(recordingError.isEmpty ? state.draft.label : recordingError)
                            .font(.callout).foregroundStyle(.secondary)
                        Spacer()
                        Picker("主键", selection: $state.draft.key) {
                            ForEach(keys.keys.sorted { $0.localizedStandardCompare($1) == .orderedAscending },
                                id: \.self) { Text($0).tag($0) }
                        }.frame(maxWidth: 168)
                    }
                    LazyVGrid(columns: [GridItem(.flexible()),GridItem(.flexible())],
                              alignment: .leading, spacing: 12) {
                        ForEach(modifiers.indices, id: \.self) { i in
                            Toggle(modifiers[i], isOn: Binding(get: { state.draft.mask & (1 << i) != 0 },
                                set: { on in
                                    if on { state.draft.mask |= 1 << i }
                                    else { state.draft.mask &= ~(1 << i) }
                                }))
                        }
                    }
                    Text("发送到当前前台应用或系统全局快捷键。").foregroundStyle(.secondary)
                case .mouse:
                    Picker("鼠标按钮", selection: $state.draft.mouse) {
                        ForEach(mouseNames.indices, id: \.self) { Text(mouseNames[$0]).tag($0) }
                    }
                    Text("在当前指针位置按下，松开手柄按钮时释放。").foregroundStyle(.secondary)
                case .app:
                    HStack {
                        Button("选择应用…") { state.chooseApp() }
                        Text("无需授权").foregroundStyle(.secondary)
                    }
                    Text(state.draft.path.isEmpty ? "请选择一个 .app 应用。" : state.draft.path)
                        .textSelection(.enabled).foregroundStyle(.secondary)
                }
                HStack {
                    Button("清除映射", role: .destructive) { state.save(nil) }
                        .disabled(state.profile[state.selected] == nil)
                    Spacer()
                    if state.drafts[state.model]?[state.selected] != nil {
                        Button("撤销编辑") { state.drafts[state.model]?[state.selected] = nil }
                    }
                    Button("保存映射") { state.save(state.draft) }.buttonStyle(.borderedProminent)
                        .tint(.teal).disabled(!state.draft.valid || state.draft == state.profile[state.selected])
                }.disabled(state.blocked)
            }
        }.frame(maxWidth: .infinity, alignment: .leading)
    }
}
