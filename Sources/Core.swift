import Foundation
import Observation

let productName = Bundle.main.object(forInfoDictionaryKey: "CFBundleName") as? String ?? "PadActions"

enum Kind: String, Codable, CaseIterable {
    case key = "键盘", mouse = "鼠标", app = "启动应用"
}

let keys = [
    "空格":49, "回车":36, "Tab":48, "Esc":53, "退格":51, "Delete":117,
    "←":123,"→":124,"↓":125,"↑":126,"Home":115,"End":119,"Page Up":116,"Page Down":121,
    "A":0,"S":1,"D":2,"F":3,"H":4,"G":5,"Z":6,"X":7,"C":8,"V":9,"B":11,
    "Q":12,"W":13,"E":14,"R":15,"Y":16,"T":17,"1":18,"2":19,"3":20,"4":21,
    "6":22,"5":23,"=":24,"9":25,"7":26,"-":27,"8":28,"0":29,"]":30,"O":31,
    "U":32,"[":33,"I":34,"P":35,"L":37,"J":38,"'":39,"K":40,";":41,"\\":42,
    ",":43,"/":44,"N":45,"M":46,".":47,"`":50,
    "F1":122,"F2":120,"F3":99,"F4":118,"F5":96,"F6":97,
    "F7":98,"F8":100,"F9":101,"F10":109,"F11":103,"F12":111
]
let sortedKeyNames = keys.keys.sorted { $0.localizedStandardCompare($1) == .orderedAscending }
let modifiers = ["⌃ Control", "⌥ Option", "⇧ Shift", "⌘ Command"]
let mouseNames = ["左键", "右键", "中键"]

struct Action: Codable, Equatable {
    var kind = Kind.key
    var key = "空格"
    var mask = 0
    var mouse = 0
    var path = ""

    var valid: Bool {
        switch kind {
        case .key: return keys[key] != nil && (0...15).contains(mask)
        case .mouse: return mouseNames.indices.contains(mouse)
        case .app: return path.hasPrefix("/") && path.hasSuffix(".app")
        }
    }
    var label: String {
        switch kind {
        case .key:
            return modifiers.indices.filter { mask & (1 << $0) != 0 }
                .map { String(modifiers[$0].first!) }.joined() + key
        case .mouse: return "鼠标" + mouseNames[mouse]
        case .app: return URL(fileURLWithPath: path).deletingPathExtension().lastPathComponent
        }
    }
    var output: String {
        kind == .mouse ? "mouse-\(mouse)" : key
    }
}

typealias Profile = [String: Action]
typealias Profiles = [String: Profile]

struct Store {
    let url: URL
    func read() throws -> Profiles {
        do {
            let data = try Data(contentsOf: url)
            let profiles = try JSONDecoder().decode(Profiles.self, from: data)
            guard profiles.values.allSatisfy({ $0.values.allSatisfy(\.valid) }) else {
                throw CocoaError(.fileReadCorruptFile)
            }
            return profiles
        } catch let error as CocoaError where error.code == .fileReadNoSuchFile {
            return [:]
        }
    }
    func save(_ profiles: Profiles) throws {
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(),
                                                withIntermediateDirectories: true)
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        try encoder.encode(profiles).write(to: url, options: .atomic)
    }
}

// One owner per output. A second binding to the same physical key cannot
// change its modifiers or release it while the first is still down.
@Observable final class Router {
    private(set) var enabled = false
    private(set) var held = Set<String>()
    @ObservationIgnored private var active = [String: Action]()
    @ObservationIgnored var emit: (Action, Bool) -> Void

    init(emit: @escaping (Action, Bool) -> Void) { self.emit = emit }

    func setEnabled(_ value: Bool) {
        enabled = value
        if !value {
            for action in active.values { emit(action, false) }
            active.removeAll()
        }
    }

    @discardableResult
    func input(_ id: String, _ down: Bool, _ action: Action?) -> Bool {
        if !down {
            held.remove(id)
            if let old = active.removeValue(forKey: id) { emit(old, false) }
            return false
        }
        guard held.insert(id).inserted else { return false }
        guard enabled, let action, action.valid else { return true }
        if action.kind != .app {
            guard !active.values.contains(where: { $0.output == action.output }) else { return true }
            active[id] = action
        }
        emit(action, true)
        return true
    }

    func detach() {
        setEnabled(false)
        held.removeAll()
    }
}
