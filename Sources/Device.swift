import GameController
import AppKit

let faces = ["Button A":"✕", "Button B":"○", "Button X":"□", "Button Y":"△"]
let names = [
    "Direction Pad Up":"方向键 ↑", "Direction Pad Down":"方向键 ↓",
    "Direction Pad Left":"方向键 ←", "Direction Pad Right":"方向键 →",
    "Left Shoulder":"左肩键 LB / L1", "Right Shoulder":"右肩键 RB / R1",
    "Left Trigger":"左扳机 LT / L2", "Right Trigger":"右扳机 RT / R2",
    "Left Thumbstick Button":"左摇杆 LS / L3", "Right Thumbstick Button":"右摇杆 RS / R3",
    "Button Menu":"菜单 Menu", "Button Options":"视图 Options", "Button Home":"主页 Home",
    "Touchpad Button":"触控板事件"
]

extension GCController {
    var model: String { productCategory + " · " + (vendorName ?? "手柄") }
    var inputs: [String: GCControllerButtonInput] {
        physicalInputProfile.buttons.filter { id, _ in
            !["Left Thumbstick ", "Right Thumbstick ", "Touchpad 1 ", "Touchpad 2 "]
                .contains(where: id.hasPrefix) || id.hasSuffix(" Button")
        }
    }
}

func makeEvent(_ action: Action, down: Bool) -> CGEvent? {
    switch action.kind {
    case .key:
        guard let code = keys[action.key],
              let event = CGEvent(keyboardEventSource: nil, virtualKey: CGKeyCode(code),
                                  keyDown: down) else { return nil }
        let flags: [CGEventFlags] = [.maskControl, .maskAlternate, .maskShift, .maskCommand]
        event.flags = flags.indices.reduce(CGEventFlags()) {
            action.mask & (1 << $1) == 0 ? $0 : $0.union(flags[$1])
        }
        return event
    case .mouse:
        let types: [CGEventType] = down ? [.leftMouseDown,.rightMouseDown,.otherMouseDown]
                                        : [.leftMouseUp,.rightMouseUp,.otherMouseUp]
        guard let point = CGEvent(source: nil)?.location, action.valid else { return nil }
        let event = CGEvent(mouseEventSource: nil, mouseType: types[action.mouse],
                            mouseCursorPosition: point, mouseButton: [.left,.right,.center][action.mouse])
        event?.setIntegerValueField(.mouseEventClickState, value: 1)
        return event
    case .app: return nil
    }
}

func recordedKey(_ code: UInt16, _ flags: NSEvent.ModifierFlags) -> Action? {
    guard let key = keys.first(where: { $0.value == Int(code) })?.key else { return nil }
    let order: [NSEvent.ModifierFlags] = [.control, .option, .shift, .command]
    let mask = order.indices.reduce(0) { flags.contains(order[$1]) ? $0 | (1 << $1) : $0 }
    return Action(key: key, mask: mask)
}

func orderedButtons(_ inputs: [String: GCControllerButtonInput]) -> [String] {
    let order = ["Button A", "Button B", "Button X", "Button Y",
                 "Direction Pad Up", "Direction Pad Down", "Direction Pad Left", "Direction Pad Right",
                 "Left Shoulder", "Right Shoulder", "Left Trigger", "Right Trigger",
                 "Left Thumbstick Button", "Right Thumbstick Button",
                 "Button Menu", "Button Options", "Button Home", "Touchpad Button"]
    return order.filter { inputs[$0] != nil } + inputs.keys.filter { !order.contains($0) }.sorted()
}
