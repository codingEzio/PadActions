import SwiftUI
import GameController

let start = DispatchTime.now().uptimeNanoseconds
_ = NSApplication.shared
let fixture = URL(fileURLWithPath: ".build").appendingPathComponent(UUID().uuidString)
let model = Model(store: Store(url: fixture.appendingPathComponent("mappings.json")))
model.router = Router { _, _ in fatalError("Unexpected output") }
model.model = "Controller"
model.buttons = (Array(names.keys) + Array(faces.keys)).sorted()
model.selected = "Button A"
let window = makeEditorWindow(state: model)
let view = window.contentView!
func layout() {
    view.needsLayout = true
    view.layoutSubtreeIfNeeded()
    CATransaction.flush()
}
func milliseconds(since time: UInt64) -> Double {
    Double(DispatchTime.now().uptimeNanoseconds - time) / 1e6
}

layout()
let first = milliseconds(since: start)
var samples = [Double]()
let buttons = ["Button A", "Button B", "Button X", "Left Trigger", "Right Thumbstick Button"]
for i in 0..<125 {
    autoreleasepool {
        let time = DispatchTime.now().uptimeNanoseconds
        let id = buttons[i % buttons.count]
        model.receive(id, true)
        layout()
        model.receive(id, false)
        layout()
        precondition(model.selected == id && model.router.held.isEmpty && !window.isVisible)
        if i >= 5 { samples.append(milliseconds(since: time)) }
    }
}
samples.sort()
try FileHandle.standardOutput.write(contentsOf: JSONEncoder().encode([
    "firstLayoutMS": first, "pairMedianMS": (samples[59] + samples[60]) / 2,
    "pairP95MS": samples[113], "pairs": Double(samples.count)
]))
print()
